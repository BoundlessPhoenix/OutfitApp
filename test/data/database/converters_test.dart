import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/database/converters.dart';
import 'package:outfit_engine/outfit_engine.dart';

void main() {
  const converter = ClothingCategoryConverter();

  // Stored in users' databases: never change these codes.
  const pinned = {
    ClothingCategory.outerwear: 'outerwear',
    ClothingCategory.top: 'top',
    ClothingCategory.dress: 'dress',
    ClothingCategory.bottom: 'bottom',
    ClothingCategory.shoes: 'shoes',
    ClothingCategory.accessory: 'accessory',
  };

  test('every category has a pinned code', () {
    expect(pinned.keys.toSet(), ClothingCategory.values.toSet());
    for (final MapEntry(key: category, value: code) in pinned.entries) {
      expect(converter.toSql(category), code);
      expect(converter.fromSql(code), category);
    }
  });

  test('an unknown code throws', () {
    expect(() => converter.fromSql('hat'), throwsFormatException);
    expect(() => converter.fromSql('Top'), throwsFormatException);
  });
}
