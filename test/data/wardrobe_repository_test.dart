import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/storage/app_storage.dart';
import 'package:outfit_app/data/storage/staged_piece.dart';
import 'package:outfit_app/data/wardrobe_repository.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_engine/outfit_engine.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late AppStorage storage;
  late AppDatabase db;
  late WardrobeRepository repo;
  late DateTime now;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('wardrobe_repo_test');
    storage = AppStorage(root.path);
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime.utc(2026, 12, 7, 9, 0, 0, 123, 456);
    repo = WardrobeRepository(db, storage, clock: () => now);
  });

  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  Future<StagedPiece> stage(String id) async {
    final dir = await storage.createStagingDir(id);
    for (final name in PieceFiles.all) {
      await File(p.join(dir.path, name)).writeAsString('$id/$name');
    }
    return StagedPiece(id: id);
  }

  Future<ClothingItem> add(String id, ClothingCategory category) async =>
      repo.addFromStaged(await stage(id), category: category);

  group('addFromStaged', () {
    test('moves the files and inserts the row with relative paths', () async {
      final item = await add('p1', ClothingCategory.top);

      expect(item.imagePath, 'wardrobe/p1/display.png');
      expect(item.thumbnailPath, 'wardrobe/p1/thumb.png');
      expect(item.originalPath, 'wardrobe/p1/original.jpg');
      expect(item.createdAt, now);
      expect(item.updatedAt, now);
      expect(Directory(storage.stagingDir('p1')).existsSync(), isFalse);
      for (final path in [
        item.imagePath,
        item.thumbnailPath,
        item.originalPath,
      ]) {
        expect(File(storage.absolute(path)).existsSync(), isTrue, reason: path);
      }
      expect(
        File(storage.absolute(item.imagePath)).readAsStringSync(),
        'p1/display.png',
      );
      expect(await repo.getItem('p1'), item);
    });

    test('a failed insert leaves no wardrobe folder', () async {
      // A row with the same id makes the insert fail after the move.
      await add('p1', ClothingCategory.top);
      await storage.deleteItemFiles('p1');
      final staged = await stage('p1');

      await expectLater(
        repo.addFromStaged(staged, category: ClothingCategory.shoes),
        throwsA(isA<SqliteException>()),
      );

      expect(Directory(storage.itemDir('p1')).existsSync(), isFalse);
      expect(
        File(p.join(storage.stagingDir('p1'), PieceFiles.display)).existsSync(),
        isTrue,
        reason: 'files go back to staging so Save can be retried',
      );
      expect((await repo.getItem('p1'))!.category, ClothingCategory.top);
    });

    test('refuses a staged piece with a missing file', () async {
      final staged = await stage('p1');
      await File(p.join(storage.stagingDir('p1'), PieceFiles.thumbnail))
          .delete();

      await expectLater(
        repo.addFromStaged(staged, category: ClothingCategory.top),
        throwsStateError,
      );
      expect(Directory(storage.itemDir('p1')).existsSync(), isFalse);
      expect(await repo.getItem('p1'), isNull);
    });

    test('never overwrites an existing wardrobe folder', () async {
      final existing = File(p.join(storage.itemDir('p1'), PieceFiles.display));
      await existing.create(recursive: true);
      await existing.writeAsString('keep me');

      await expectLater(
        repo.addFromStaged(await stage('p1'), category: ClothingCategory.top),
        throwsStateError,
      );
      expect(existing.readAsStringSync(), 'keep me');
      expect(await repo.getItem('p1'), isNull);
    });
  });

  test('watchItems emits body order, newest first, then id', () async {
    final t0 = now;
    now = t0;
    await add('shoes-a', ClothingCategory.shoes);
    await add('top-old', ClothingCategory.top);
    now = t0.add(const Duration(milliseconds: 1));
    await add('top-new', ClothingCategory.top);
    await add('coat', ClothingCategory.outerwear);
    await add('top-b', ClothingCategory.top);
    await add('top-a', ClothingCategory.top);

    final items = await repo.watchItems().first;

    expect(items.map((i) => i.id), [
      'coat',
      'top-a',
      'top-b',
      'top-new',
      'top-old',
      'shoes-a',
    ]);
  });

  test('watchItems emits again after a change', () async {
    final emitted = <List<String>>[];
    final sub = repo.watchItems().listen(
      (items) => emitted.add([for (final i in items) i.id]),
    );
    addTearDown(sub.cancel);
    await pumpEventQueue();

    await add('p1', ClothingCategory.top);
    await pumpEventQueue();
    await repo.deleteItem('p1');
    await pumpEventQueue();

    expect(emitted, [
      <String>[],
      ['p1'],
      <String>[],
    ]);
  });

  test('updateItem persists the category and bumps updatedAt', () async {
    final created = await add('p1', ClothingCategory.top);
    now = now.add(const Duration(seconds: 5, microseconds: 7));

    final updated = await repo.updateItem(
      'p1',
      category: ClothingCategory.dress,
    );

    expect(
      updated,
      created.copyWith(category: ClothingCategory.dress, updatedAt: now),
    );
    expect(await repo.getItem('p1'), updated);
  });

  test('updateItem returns null for a missing piece', () async {
    expect(
      await repo.updateItem('nope', category: ClothingCategory.top),
      isNull,
    );
  });

  test('deleteItem removes the row and the folder only', () async {
    await add('p1', ClothingCategory.top);
    final other = await add('p2', ClothingCategory.bottom);

    await repo.deleteItem('p1');

    expect(await repo.getItem('p1'), isNull);
    expect(Directory(storage.itemDir('p1')).existsSync(), isFalse);
    expect(await repo.getItem('p2'), other);
    expect(File(storage.absolute(other.imagePath)).existsSync(), isTrue);
  });

  test('stores the pinned category code', () async {
    await add('p1', ClothingCategory.bottom);
    final row = await db
        .customSelect("SELECT category FROM clothing_items WHERE id = 'p1'")
        .getSingle();
    expect(row.read<String>('category'), 'bottom');
  });
}
