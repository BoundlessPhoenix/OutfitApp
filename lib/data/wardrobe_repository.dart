import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show protected;
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/imaging/piece_analyzer.dart';
import 'package:outfit_app/data/saved_outfits_repository.dart';
import 'package:outfit_app/data/storage/analyze_files.dart';
import 'package:outfit_app/data/storage/app_storage.dart';
import 'package:outfit_app/data/storage/photo_hash.dart';
import 'package:outfit_app/data/storage/staged_piece.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_engine/outfit_engine.dart';
import 'package:path/path.dart' as p;

/// Body order, then newest first, then id, so the order never depends on the database.
int compareClothingItems(ClothingItem a, ClothingItem b) {
  final byCategory = a.category.index.compareTo(b.category.index);
  if (byCategory != 0) return byCategory;
  final byNewest = b.createdAt.compareTo(a.createdAt);
  if (byNewest != 0) return byNewest;
  return a.id.compareTo(b.id);
}

/// The staged photo is byte for byte one a saved piece already has.
class DuplicatePieceException implements Exception {
  const DuplicatePieceException();

  @override
  String toString() => 'DuplicatePieceException';
}

const FileHasher _defaultHasher = hashFiles;

class WardrobeRepository {
  WardrobeRepository(
    this._db,
    this._storage, {
    DateTime Function()? clock,
    FileHasher? hashFiles,
    PieceAnalyzer? analyze,
  }) : _clock = clock ?? (() => DateTime.now().toUtc()),
       _hashFiles = hashFiles ?? _defaultHasher,
       _analyze = analyze ?? analyzeFiles;

  final AppDatabase _db;
  final AppStorage _storage;
  final DateTime Function() _clock;
  final FileHasher _hashFiles;
  final PieceAnalyzer _analyze;
  Future<void>? _backfill;
  Future<void>? _analysis;

  Stream<List<ClothingItem>> watchItems() => _db
      .select(_db.clothingItems)
      .watch()
      .map(
        (rows) => List<ClothingItem>.unmodifiable(
          List<ClothingItem>.of(rows)..sort(compareClothingItems),
        ),
      );

  Future<ClothingItem?> getItem(String id) => (_db.select(
    _db.clothingItems,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Whether a saved piece has the staged photo; false if it can't be read.
  Future<bool> isDuplicate(StagedPiece staged) async {
    final hash = await photoHashOf(staged);
    if (hash == null) return false;
    await backfillPhotoHashes();
    return _hashTaken(hash);
  }

  /// Refuses a saved photo, then moves the staged folder into `wardrobe/` and inserts the row.
  Future<ClothingItem> addFromStaged(
    StagedPiece staged, {
    required GarmentType type,
  }) async {
    final stagingDir = Directory(_storage.stagingDir(staged.id));
    for (final name in PieceFiles.all) {
      if (!await File(p.join(stagingDir.path, name)).exists()) {
        throw StateError('Staged piece ${staged.id} is missing $name');
      }
    }
    final hash = await photoHashOf(staged);
    if (hash == null) {
      throw StateError('Staged piece ${staged.id} has an unreadable original');
    }
    await backfillPhotoHashes();
    if (await _hashTaken(hash)) throw const DuplicatePieceException();
    final analysis = await _analyzeStaged(stagingDir.path);

    final target = _storage.itemDir(staged.id);
    if (await Directory(target).exists()) {
      throw StateError('Piece ${staged.id} already has a wardrobe folder');
    }
    await Directory(_storage.wardrobeRoot).create(recursive: true);
    await stagingDir.rename(target);

    final now = _clock();
    final item = ClothingItem(
      id: staged.id,
      category: type.category,
      typeCode: type.code,
      imagePath: _storage.itemRelativePath(staged.id, PieceFiles.display),
      thumbnailPath: _storage.itemRelativePath(staged.id, PieceFiles.thumbnail),
      originalPath: _storage.itemRelativePath(staged.id, PieceFiles.original),
      createdAt: now,
      updatedAt: now,
      analysis: analysis,
      analysisVersion: analysis == null ? null : analysisVersion,
    );
    try {
      await insertPiece(item, hash);
    } catch (_) {
      await _returnToStaging(target, staged.id);
      rethrow;
    }
    return item;
  }

  /// Sets a piece's type and its category, and bumps `updatedAt`; null if it's gone.
  Future<ClothingItem?> updateType(String id, GarmentType type) async {
    final count =
        await (_db.update(
          _db.clothingItems,
        )..where((t) => t.id.equals(id))).write(
          ClothingItemsCompanion(
            category: Value(type.category),
            typeCode: Value(type.code),
            updatedAt: Value(_clock()),
          ),
        );
    return count == 0 ? null : getItem(id);
  }

  /// Deletes the row and every saved outfit wearing it, then the folder (best effort).
  Future<void> deleteItem(String id) async {
    await deletePieceRows(id);
    await _storage.deleteItemFiles(id);
  }

  /// Hashes the originals of pieces saved without a hash, once per instance; never throws.
  Future<void> backfillPhotoHashes() => _backfill ??= _runBackfill();

  /// Analyzes pieces with no or an older analysis, once per instance; never throws.
  Future<void> analyzePieces() => _analysis ??= _runAnalysis();

  /// The staged `original.jpg`'s hash, or null if it can't be read.
  @protected
  Future<String?> photoHashOf(StagedPiece staged) async {
    final hashes = await _hashFiles([
      p.join(_storage.stagingDir(staged.id), PieceFiles.original),
    ]);
    return hashes.isEmpty ? null : hashes.first;
  }

  /// Inserts [item] with [photoHash] in one transaction; throws [DuplicatePieceException] if it's taken.
  @protected
  Future<void> insertPiece(ClothingItem item, String photoHash) =>
      _db.transaction(() async {
        if (await _hashTaken(photoHash)) throw const DuplicatePieceException();
        await _db
            .into(_db.clothingItems)
            .insert(
              ClothingItemsCompanion.insert(
                id: item.id,
                category: item.category,
                imagePath: item.imagePath,
                thumbnailPath: item.thumbnailPath,
                originalPath: item.originalPath,
                createdAt: item.createdAt,
                updatedAt: item.updatedAt,
                photoHash: Value(photoHash),
                typeCode: Value(item.typeCode),
                analysis: Value(item.analysis),
                analysisVersion: Value(item.analysisVersion),
              ),
            );
      });

  /// The ids of the saved outfits wearing piece [id].
  Future<List<String>> savedOutfitsWearing(String id) async => [
    for (final row in await _db.select(_db.savedOutfits).get())
      if (savedOutfitPieceIds(row.pieceIds).contains(id)) row.pieceIds,
  ];

  /// Deletes [id]'s row and the saved outfits wearing it, in one transaction.
  @protected
  Future<void> deletePieceRows(String id) => _db.transaction(() async {
    final wearing = await savedOutfitsWearing(id);
    await (_db.delete(
      _db.savedOutfits,
    )..where((t) => t.pieceIds.isIn(wearing))).go();
    await (_db.delete(_db.clothingItems)..where((t) => t.id.equals(id))).go();
  });

  Future<bool> _hashTaken(String hash) async {
    final query = _db.select(_db.clothingItems)
      ..where((t) => t.photoHash.equals(hash))
      ..limit(1);
    return (await query.get()).isNotEmpty;
  }

  Future<void> _runBackfill() async {
    try {
      final query = _db.select(_db.clothingItems)
        ..where((t) => t.photoHash.isNull())
        ..orderBy([(t) => OrderingTerm(expression: t.id)]);
      final rows = await query.get();
      if (rows.isEmpty) return;
      final hashes = await _hashFiles([
        for (final row in rows) _storage.absolute(row.originalPath),
      ]);
      await _db.transaction(() async {
        for (final (i, row) in rows.indexed) {
          final hash = hashes[i];
          if (hash == null) continue;
          final update = _db.update(_db.clothingItems)
            ..where((t) => t.id.equals(row.id) & t.photoHash.isNull());
          await update.write(ClothingItemsCompanion(photoHash: Value(hash)));
        }
      });
    } catch (_) {
      // Rows left NULL stay saved, just unmatched; the next app run retries them.
    }
  }

  // Save never fails because of analysis: a NULL row is retried at the next launch.
  Future<PieceAnalysis?> _analyzeStaged(String stagingDir) async {
    try {
      return (await _analyze([p.join(stagingDir, PieceFiles.display)])).single;
    } catch (_) {
      return null;
    }
  }

  Future<void> _runAnalysis() async {
    try {
      final query = _db.select(_db.clothingItems)
        ..where(_staleAnalysis)
        ..orderBy([(t) => OrderingTerm(expression: t.id)]);
      final rows = await query.get();
      if (rows.isEmpty) return;
      final analyses = await _analyze([
        for (final row in rows) _storage.absolute(row.imagePath),
      ]);
      await _db.transaction(() async {
        for (final (i, row) in rows.indexed) {
          final analysis = analyses[i];
          if (analysis == null) continue;
          // Only the analysis columns, and only if no fresher analysis landed meanwhile.
          final update = _db.update(_db.clothingItems)
            ..where((t) => t.id.equals(row.id) & _staleAnalysis(t));
          await update.write(
            ClothingItemsCompanion(
              analysis: Value(analysis),
              analysisVersion: const Value(analysisVersion),
            ),
          );
        }
      });
    } catch (_) {
      // Rows keep their old analysis (or NULL); the next app run retries them.
    }
  }

  static Expression<bool> _staleAnalysis($ClothingItemsTable t) =>
      t.analysisVersion.isNull() |
      t.analysisVersion.isSmallerThanValue(analysisVersion);

  // Keeps the files so Save can be retried; deletes them only if the move back fails.
  Future<void> _returnToStaging(String target, String id) async {
    try {
      await Directory(_storage.stagingRoot).create(recursive: true);
      await Directory(target).rename(_storage.stagingDir(id));
    } on FileSystemException {
      await _storage.deleteItemFiles(id);
    }
  }
}
