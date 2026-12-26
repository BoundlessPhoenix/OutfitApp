import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/database/app_database.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;
import 'generated/schema_v4.dart' as v4;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  test('migration from v1 to v2 does not corrupt data', () async {
    // a and b are the same photo added twice, as an old build allowed.
    const oldClothingItemsData = <v1.ClothingItemsData>[
      v1.ClothingItemsData(
        id: 'a',
        category: 'top',
        imagePath: 'wardrobe/a/display.png',
        thumbnailPath: 'wardrobe/a/thumb.png',
        originalPath: 'wardrobe/a/original.jpg',
        createdAt: '2026-12-08T09:15:30.123456Z',
        updatedAt: '2026-12-08T09:15:30.123456Z',
      ),
      v1.ClothingItemsData(
        id: 'b',
        category: 'top',
        imagePath: 'wardrobe/b/display.png',
        thumbnailPath: 'wardrobe/b/thumb.png',
        originalPath: 'wardrobe/b/original.jpg',
        createdAt: '2026-12-08T09:16:02.000001Z',
        updatedAt: '2026-12-08T09:16:02.000001Z',
      ),
      v1.ClothingItemsData(
        id: 'c',
        category: 'dress',
        imagePath: 'wardrobe/c/display.png',
        thumbnailPath: 'wardrobe/c/thumb.png',
        originalPath: 'wardrobe/c/original.jpg',
        createdAt: '2026-12-07T18:00:00.000Z',
        updatedAt: '2026-12-09T08:30:00.500Z',
      ),
    ];
    final expectedNewClothingItemsData = [
      for (final row in oldClothingItemsData)
        v2.ClothingItemsData(
          id: row.id,
          category: row.category,
          imagePath: row.imagePath,
          thumbnailPath: row.thumbnailPath,
          originalPath: row.originalPath,
          createdAt: row.createdAt,
          updatedAt: row.updatedAt,
        ),
    ];

    const oldAppSettingsData = <v1.AppSettingsData>[
      v1.AppSettingsData(key: 'outfits.index', value: '4'),
      v1.AppSettingsData(key: 'outfits.seed', value: '305419896'),
    ];
    const expectedNewAppSettingsData = <v2.AppSettingsData>[
      v2.AppSettingsData(key: 'outfits.index', value: '4'),
      v2.AppSettingsData(key: 'outfits.seed', value: '305419896'),
    ];

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.clothingItems, oldClothingItemsData);
        batch.insertAll(oldDb.appSettings, oldAppSettingsData);
      },
      validateItems: (newDb) async {
        expect(
          await (newDb.select(
            newDb.clothingItems,
          )..orderBy([(t) => OrderingTerm(expression: t.id)])).get(),
          expectedNewClothingItemsData,
        );
        expect(
          await (newDb.select(
            newDb.appSettings,
          )..orderBy([(t) => OrderingTerm(expression: t.key)])).get(),
          expectedNewAppSettingsData,
        );
      },
    );
  });

  test('migration from v2 to v3 does not corrupt data', () async {
    // a's photo is hashed; b was saved before the backfill reached it.
    const oldClothingItemsData = <v2.ClothingItemsData>[
      v2.ClothingItemsData(
        id: 'a',
        category: 'top',
        imagePath: 'wardrobe/a/display.png',
        thumbnailPath: 'wardrobe/a/thumb.png',
        originalPath: 'wardrobe/a/original.jpg',
        createdAt: '2026-12-08T09:15:30.123456Z',
        updatedAt: '2026-12-08T09:15:30.123456Z',
        photoHash: 'hash-a',
      ),
      v2.ClothingItemsData(
        id: 'b',
        category: 'bottom',
        imagePath: 'wardrobe/b/display.png',
        thumbnailPath: 'wardrobe/b/thumb.png',
        originalPath: 'wardrobe/b/original.jpg',
        createdAt: '2026-12-07T18:00:00.000Z',
        updatedAt: '2026-12-09T08:30:00.500Z',
      ),
    ];
    const oldAppSettingsData = <v2.AppSettingsData>[
      v2.AppSettingsData(key: 'outfits.index', value: '4'),
      v2.AppSettingsData(key: 'outfits.seed', value: '305419896'),
    ];
    List<Map<String, Object?>> json(Iterable<DataClass> rows) => [
      for (final row in rows) row.toJson(),
    ];

    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 3,
      createOld: v2.DatabaseAtV2.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.clothingItems, oldClothingItemsData);
        batch.insertAll(oldDb.appSettings, oldAppSettingsData);
      },
      validateItems: (newDb) async {
        expect(
          json(
            await (newDb.select(
              newDb.clothingItems,
            )..orderBy([(t) => OrderingTerm(expression: t.id)])).get(),
          ),
          json(oldClothingItemsData),
        );
        expect(
          json(
            await (newDb.select(
              newDb.appSettings,
            )..orderBy([(t) => OrderingTerm(expression: t.key)])).get(),
          ),
          json(oldAppSettingsData),
        );
        expect(await newDb.select(newDb.savedOutfits).get(), isEmpty);
      },
    );
  });

  test('migration from v3 to v4 does not corrupt data', () async {
    const oldClothingItemsData = <v3.ClothingItemsData>[
      v3.ClothingItemsData(
        id: 'a',
        category: 'top',
        imagePath: 'wardrobe/a/display.png',
        thumbnailPath: 'wardrobe/a/thumb.png',
        originalPath: 'wardrobe/a/original.jpg',
        createdAt: '2026-12-08T09:15:30.123456Z',
        updatedAt: '2026-12-08T09:15:30.123456Z',
        photoHash: 'hash-a',
      ),
      v3.ClothingItemsData(
        id: 'b',
        category: 'bottom',
        imagePath: 'wardrobe/b/display.png',
        thumbnailPath: 'wardrobe/b/thumb.png',
        originalPath: 'wardrobe/b/original.jpg',
        createdAt: '2026-12-07T18:00:00.000Z',
        updatedAt: '2026-12-09T08:30:00.500Z',
      ),
    ];
    const oldAppSettingsData = <v3.AppSettingsData>[
      v3.AppSettingsData(key: 'outfits.index', value: '4'),
      v3.AppSettingsData(key: 'outfits.seed', value: '305419896'),
    ];
    const oldSavedOutfitsData = <v3.SavedOutfitsData>[
      v3.SavedOutfitsData(pieceIds: 'a,b', savedAt: '2026-12-18T10:00:00.25Z'),
    ];
    List<Map<String, Object?>> json(Iterable<DataClass> rows) => [
      for (final row in rows) row.toJson(),
    ];

    await verifier.testWithDataIntegrity(
      oldVersion: 3,
      newVersion: 4,
      createOld: v3.DatabaseAtV3.new,
      createNew: v4.DatabaseAtV4.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.clothingItems, oldClothingItemsData);
        batch.insertAll(oldDb.appSettings, oldAppSettingsData);
        batch.insertAll(oldDb.savedOutfits, oldSavedOutfitsData);
      },
      validateItems: (newDb) async {
        expect(
          json(
            await (newDb.select(
              newDb.clothingItems,
            )..orderBy([(t) => OrderingTerm(expression: t.id)])).get(),
          ),
          [
            for (final row in json(oldClothingItemsData))
              {
                ...row,
                'typeCode': null,
                'analysis': null,
                'analysisVersion': null,
              },
          ],
        );
        expect(
          json(
            await (newDb.select(
              newDb.appSettings,
            )..orderBy([(t) => OrderingTerm(expression: t.key)])).get(),
          ),
          json(oldAppSettingsData),
        );
        expect(
          json(await newDb.select(newDb.savedOutfits).get()),
          json(oldSavedOutfitsData),
        );
      },
    );
  });
}
