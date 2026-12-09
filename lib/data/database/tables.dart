import 'package:drift/drift.dart';
import 'package:outfit_app/data/database/converters.dart';
import 'package:outfit_app/domain/clothing_item.dart';

@UseRowClass(ClothingItem)
class ClothingItems extends Table {
  TextColumn get id => text()();
  TextColumn get category => text().map(const ClothingCategoryConverter())();
  TextColumn get imagePath => text()();
  TextColumn get thumbnailPath => text()();
  TextColumn get originalPath => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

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
