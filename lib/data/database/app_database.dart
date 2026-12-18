import 'package:drift/drift.dart';
import 'package:outfit_app/data/database/app_database.steps.dart';
import 'package:outfit_app/data/database/converters.dart';
import 'package:outfit_app/data/database/tables.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_engine/outfit_engine.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [ClothingItems, AppSettings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 2;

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
      )(m, from, to),
    ),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
