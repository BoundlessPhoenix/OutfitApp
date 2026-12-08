import 'package:drift/drift.dart';
import 'package:outfit_app/data/database/converters.dart';
import 'package:outfit_app/data/database/tables.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_engine/outfit_engine.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [ClothingItems, AppSettings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
