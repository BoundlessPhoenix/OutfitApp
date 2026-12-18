import 'package:drift/drift.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// Stores categories as pinned codes, so renaming an enum value never breaks old rows.
class ClothingCategoryConverter
    extends TypeConverter<ClothingCategory, String> {
  const ClothingCategoryConverter();

  @override
  ClothingCategory fromSql(String fromDb) => switch (fromDb) {
    'outerwear' => ClothingCategory.outerwear,
    'top' => ClothingCategory.top,
    'dress' => ClothingCategory.dress,
    'bottom' => ClothingCategory.bottom,
    'shoes' => ClothingCategory.shoes,
    'accessory' => ClothingCategory.accessory,
    _ => throw FormatException('Unknown clothing category code', fromDb),
  };

  @override
  String toSql(ClothingCategory value) => switch (value) {
    ClothingCategory.outerwear => 'outerwear',
    ClothingCategory.top => 'top',
    ClothingCategory.dress => 'dress',
    ClothingCategory.bottom => 'bottom',
    ClothingCategory.shoes => 'shoes',
    ClothingCategory.accessory => 'accessory',
  };
}
