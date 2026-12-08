import 'package:outfit_engine/outfit_engine.dart';

WardrobePiece piece(String id, ClothingCategory category) =>
    WardrobePiece(id: id, category: category);

List<WardrobePiece> pieces(ClothingCategory category, List<String> ids) => [
  for (final id in ids) piece(id, category),
];

/// Every category, several pieces each.
final List<WardrobePiece> capsuleWardrobe = [
  ...pieces(ClothingCategory.top, ['top-linen', 'top-stripe', 'top-tee']),
  ...pieces(ClothingCategory.bottom, ['bottom-chino', 'bottom-denim']),
  ...pieces(ClothingCategory.dress, ['dress-midi', 'dress-wrap']),
  ...pieces(ClothingCategory.outerwear, ['outer-blazer', 'outer-trench']),
  ...pieces(ClothingCategory.shoes, [
    'shoes-boot',
    'shoes-loafer',
    'shoes-sneaker',
  ]),
  ...pieces(ClothingCategory.accessory, ['acc-belt', 'acc-scarf']),
];

/// Dresses only as bases: the top has no bottoms, and there are no shoes.
final List<WardrobePiece> dressWardrobe = [
  ...pieces(ClothingCategory.dress, [
    'dress-maxi',
    'dress-shift',
    'dress-slip',
  ]),
  ...pieces(ClothingCategory.top, ['top-cami']),
  ...pieces(ClothingCategory.outerwear, ['outer-denim']),
  ...pieces(ClothingCategory.accessory, ['acc-hat', 'acc-necklace']),
];
