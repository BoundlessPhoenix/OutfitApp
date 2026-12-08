import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// File names inside a piece's folder (staging and wardrobe alike).
abstract final class PieceFiles {
  static const display = 'display.png';
  static const thumbnail = 'thumb.png';
  static const original = 'original.jpg';
  static const all = [display, thumbnail, original];
}

/// The app's storage root and its layout: database, `staging/<id>/`, `wardrobe/<id>/`.
class AppStorage {
  AppStorage(this.root);

  /// Absolute path of the root; resolve on the main isolate, then pass it into isolates.
  final String root;

  static final _idPattern = RegExp(r'^[A-Za-z0-9-]+$');

  /// Resolves the application support directory and makes sure it exists.
  static Future<AppStorage> open() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return AppStorage(dir.path);
  }

  String get databasePath => p.join(root, 'outfit_app.sqlite');
  String get stagingRoot => p.join(root, 'staging');
  String get wardrobeRoot => p.join(root, 'wardrobe');

  String stagingDir(String id) => p.join(stagingRoot, _checkId(id));
  String itemDir(String id) => p.join(wardrobeRoot, _checkId(id));

  /// The stored, POSIX-style relative path of a file in an item's folder.
  String itemRelativePath(String id, String fileName) =>
      p.posix.join('wardrobe', _checkId(id), fileName);

  /// The POSIX-style relative path of a file in a staged piece's folder.
  String stagingRelativePath(String id, String fileName) =>
      p.posix.join('staging', _checkId(id), fileName);

  /// Turns a stored relative path into an absolute one for this device.
  String absolute(String relativePath) =>
      p.joinAll([root, ...p.posix.split(relativePath)]);

  /// Creates an empty staging folder for [id], replacing any leftover one.
  Future<Directory> createStagingDir(String id) async {
    final dir = Directory(stagingDir(id));
    if (await dir.exists()) await dir.delete(recursive: true);
    return dir.create(recursive: true);
  }

  /// Best-effort removal of one staged piece.
  Future<void> discardStaging(String id) => _deleteQuietly(stagingDir(id));

  /// Clears `staging/` at startup. Never touches `wardrobe/`.
  Future<void> sweepStaging() => _deleteQuietly(stagingRoot);

  /// Best-effort removal of a saved piece's folder.
  Future<void> deleteItemFiles(String id) => _deleteQuietly(itemDir(id));

  static String _checkId(String id) {
    if (!_idPattern.hasMatch(id)) {
      throw ArgumentError.value(id, 'id', 'Not a valid piece id');
    }
    return id;
  }

  static Future<void> _deleteQuietly(String path) async {
    final dir = Directory(path);
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } on FileSystemException {
      // A leftover folder is harmless; the next sweep or delete retries.
    }
  }
}
