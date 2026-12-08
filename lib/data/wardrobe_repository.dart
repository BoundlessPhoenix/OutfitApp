import 'dart:io';

import 'package:drift/drift.dart';
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/storage/app_storage.dart';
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

class WardrobeRepository {
  WardrobeRepository(this._db, this._storage, {DateTime Function()? clock})
    : _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final AppStorage _storage;
  final DateTime Function() _clock;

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

  /// Moves the staged folder into `wardrobe/`, then inserts the row.
  Future<ClothingItem> addFromStaged(
    StagedPiece staged, {
    required ClothingCategory category,
  }) async {
    final stagingDir = Directory(_storage.stagingDir(staged.id));
    for (final name in PieceFiles.all) {
      if (!await File(p.join(stagingDir.path, name)).exists()) {
        throw StateError('Staged piece ${staged.id} is missing $name');
      }
    }
    final target = _storage.itemDir(staged.id);
    if (await Directory(target).exists()) {
      throw StateError('Piece ${staged.id} already has a wardrobe folder');
    }
    await Directory(_storage.wardrobeRoot).create(recursive: true);
    await stagingDir.rename(target);

    final now = _clock();
    final item = ClothingItem(
      id: staged.id,
      category: category,
      imagePath: _storage.itemRelativePath(staged.id, PieceFiles.display),
      thumbnailPath: _storage.itemRelativePath(staged.id, PieceFiles.thumbnail),
      originalPath: _storage.itemRelativePath(staged.id, PieceFiles.original),
      createdAt: now,
      updatedAt: now,
    );
    try {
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
            ),
          );
    } catch (_) {
      await _returnToStaging(target, staged.id);
      rethrow;
    }
    return item;
  }

  /// Changes a piece's category and bumps `updatedAt`; null if it's gone.
  Future<ClothingItem?> updateItem(
    String id, {
    required ClothingCategory category,
  }) async {
    final count =
        await (_db.update(
          _db.clothingItems,
        )..where((t) => t.id.equals(id))).write(
          ClothingItemsCompanion(
            category: Value(category),
            updatedAt: Value(_clock()),
          ),
        );
    return count == 0 ? null : getItem(id);
  }

  /// Deletes the row first, then the folder (best effort).
  Future<void> deleteItem(String id) async {
    await (_db.delete(_db.clothingItems)..where((t) => t.id.equals(id))).go();
    await _storage.deleteItemFiles(id);
  }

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
