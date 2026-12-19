import 'package:drift/drift.dart';
import 'package:outfit_app/data/database/app_database.steps.dart';
import 'package:outfit_app/data/database/converters.dart';
import 'package:outfit_app/data/database/tables.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_engine/outfit_engine.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [ClothingItems, AppSettings, SavedOutfits])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    // One transaction, so a crash mid-upgrade also rolls back user_version.
    onUpgrade: (m, from, to) => transaction(
      () => stepByStep(
        from1To2: (m, schema) async {
          await m.addColumn(
            schema.clothingItems,
            schema.clothingItems.photoHash,
          );
          await m.createIndex(schema.clothingItemsPhotoHash);
        },
        from2To3: (m, schema) => m.createTable(schema.savedOutfits),
        from3To4: (m, schema) async {
          final items = schema.clothingItems;
          await m.addColumn(items, items.typeCode);
          await m.addColumn(items, items.analysis);
          await m.addColumn(items, items.analysisVersion);
        },
      )(m, from, to),
    ),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
