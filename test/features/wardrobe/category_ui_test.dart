import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/widgets/piece_art.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';
import 'package:outfit_engine/outfit_engine.dart';

void main() {
  test('every category has its title-case label and literal shape', () {
    expect(
      {for (final c in ClothingCategory.values) c: (c.label, c.shape)},
      {
        ClothingCategory.outerwear: ('Outerwear', PieceShape.jacket),
        ClothingCategory.top: ('Top', PieceShape.tee),
        ClothingCategory.dress: ('Dress', PieceShape.dress),
        ClothingCategory.bottom: ('Bottoms', PieceShape.trousers),
        ClothingCategory.shoes: ('Shoes', PieceShape.sneakers),
        ClothingCategory.accessory: ('Accessory', PieceShape.bag),
      },
    );
  });
}
