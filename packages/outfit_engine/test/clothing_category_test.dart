import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

void main() {
  test('categories are declared in head-to-toe body order', () {
    expect(ClothingCategory.values, [
      ClothingCategory.outerwear,
      ClothingCategory.top,
      ClothingCategory.dress,
      ClothingCategory.bottom,
      ClothingCategory.shoes,
      ClothingCategory.accessory,
    ]);
  });
}
