import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:outfit_app/data/imaging/cutout_pipeline.dart';
import 'package:outfit_app/data/storage/app_storage.dart';
import 'package:outfit_app/data/storage/staged_piece.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

/// Runs the cutout off the UI isolate and stages its files for Save.
class CutoutRunner {
  CutoutRunner(this._storage, {String Function()? newId})
    : _newId = newId ?? (() => const Uuid().v4());

  final AppStorage _storage;
  final String Function() _newId;

  /// Reads [sourcePath] (never changes it) and stages the result.
  Future<StagedPiece> stage(String sourcePath) async {
    final id = _newId();
    final dir = (await _storage.createStagingDir(id)).path;
    final String? preview;
    final CutoutStatus status;
    try {
      (status, preview) = await Isolate.run(() => _cut(sourcePath, dir));
    } catch (_) {
      await _storage.discardStaging(id);
      rethrow;
    }
    return StagedPiece(
      id: id,
      status: status,
      previewPath: preview == null
          ? null
          : _storage.stagingRelativePath(id, preview),
    );
  }

  Future<void> discard(StagedPiece staged) =>
      _storage.discardStaging(staged.id);

  /// Whether every file Save needs is still in the piece's staging folder.
  Future<bool> hasFiles(StagedPiece staged) async {
    for (final name in PieceFiles.all) {
      if (!await File(p.join(_storage.stagingDir(staged.id), name)).exists()) {
        return false;
      }
    }
    return true;
  }
}

// Runs in the worker isolate; only paths go in and a status and file name come out.
Future<(CutoutStatus, String?)> _cut(String sourcePath, String dir) async {
  final Uint8List bytes;
  try {
    bytes = await File(sourcePath).readAsBytes();
  } on FileSystemException {
    return (CutoutStatus.unreadable, null);
  }
  final result = runCutout(bytes);
  Future<void> write(String name, Uint8List data) =>
      File(p.join(dir, name)).writeAsBytes(data, flush: true);

  final original = result.original;
  if (result.status == CutoutStatus.ok) {
    await write(PieceFiles.display, result.display!);
    await write(PieceFiles.thumbnail, result.thumbnail!);
    await write(PieceFiles.original, original!);
    return (CutoutStatus.ok, PieceFiles.display);
  }
  if (original == null) return (result.status, null);
  await write(PieceFiles.original, original);
  return (result.status, PieceFiles.original);
}
