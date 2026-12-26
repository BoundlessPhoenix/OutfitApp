import 'package:outfit_app/app/widgets/piece_art.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// Title-case label and literal silhouette for each clothing category.
extension ClothingCategoryUi on ClothingCategory {
  String get label => switch (this) {
    ClothingCategory.top => 'Top',
    ClothingCategory.bottom => 'Bottoms',
    ClothingCategory.dress => 'Dress',
    ClothingCategory.outerwear => 'Outerwear',
    ClothingCategory.shoes => 'Shoes',
    ClothingCategory.accessory => 'Accessory',
  };

  PieceShape get shape => switch (this) {
    ClothingCategory.top => PieceShape.tee,
    ClothingCategory.bottom => PieceShape.trousers,
    ClothingCategory.dress => PieceShape.dress,
    ClothingCategory.outerwear => PieceShape.jacket,
    ClothingCategory.shoes => PieceShape.sneakers,
    ClothingCategory.accessory => PieceShape.bag,
  };
}

extension ClothingItemUi on ClothingItem {
  /// The type's label ("Polo"), or the category's for Other and untyped pieces.
  String get displayLabel => switch (type) {
    final type? when !type.isOther => type.label,
    _ => category.label,
  };
}
