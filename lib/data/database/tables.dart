import 'package:drift/drift.dart';
import 'package:outfit_app/data/database/converters.dart';
import 'package:outfit_app/domain/clothing_item.dart';

@UseRowClass(ClothingItem)
@TableIndex(name: 'clothing_items_photo_hash', columns: {#photoHash})
class ClothingItems extends Table {
  TextColumn get id => text()();
  TextColumn get category => text().map(const ClothingCategoryConverter())();
  TextColumn get imagePath => text()();
  TextColumn get thumbnailPath => text()();
  TextColumn get originalPath => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  // SHA-256 of original.jpg; not unique, since v1 installs may hold duplicates.
  TextColumn get photoHash => text().nullable()();
  // GarmentType.code within the row's category; NULL = untyped.
  TextColumn get typeCode => text().nullable()();
  TextColumn get analysis =>
      text().nullable().map(const PieceAnalysisConverter())();
  IntColumn get analysisVersion => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('AppSetting')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DataClassName('SavedOutfitRow')
class SavedOutfits extends Table {
  // The piece ids sorted by code unit and comma-joined, so a combination is saved once.
  TextColumn get pieceIds => text()();
  DateTimeColumn get savedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {pieceIds};
}
