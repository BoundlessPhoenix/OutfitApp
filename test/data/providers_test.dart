import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/data/storage/app_storage.dart';
import 'package:outfit_app/data/storage/staged_piece.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_engine/outfit_engine.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('providers_test');
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appStorageProvider.overrideWithValue(AppStorage(root.path)),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
    await root.delete(recursive: true);
  });

  test('storage and database must be overridden', () {
    final bare = ProviderContainer();
    addTearDown(bare.dispose);
    expect(() => bare.read(appStorageProvider), throwsA(anything));
    expect(() => bare.read(appDatabaseProvider), throwsA(anything));
  });

  test('wardrobeItemsProvider follows the repository', () async {
    final sub = container.listen(wardrobeItemsProvider, (_, _) {});
    addTearDown(sub.close);
    expect(await container.read(wardrobeItemsProvider.future), isEmpty);

    final storage = container.read(appStorageProvider);
    final dir = await storage.createStagingDir('p1');
    for (final name in PieceFiles.all) {
      await File(p.join(dir.path, name)).writeAsString(name);
    }
    await container
        .read(wardrobeRepositoryProvider)
        .addFromStaged(
          const StagedPiece(id: 'p1'),
          category: ClothingCategory.top,
        );
    await pumpEventQueue();

    final List<ClothingItem> items = sub.read().requireValue;
    expect(items.map((i) => i.id), ['p1']);
  });

  test('pieceImageProvider resolves relative paths under the root', () {
    final image = container.read(pieceImageProvider)('wardrobe/p1/thumb.png');
    expect(image, isA<FileImage>());
    expect(
      (image as FileImage).file.path,
      p.join(root.path, 'wardrobe', 'p1', 'thumb.png'),
    );
  });

  test('the settings repository uses the same database', () async {
    final repo = container.read(settingsRepositoryProvider);
    await repo.setOutfitIndex(3);
    expect(await container.read(settingsRepositoryProvider).outfitIndex(), 3);
  });
}
