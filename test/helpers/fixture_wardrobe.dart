import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_engine/outfit_engine.dart';

import 'test_app.dart';

/// Fixed so every test sees the same sequence of ideas.
const fixtureSeed = 7;

/// A small wardrobe with every category, a dress and more than one top, bottom and shoe.
final fixtureWardrobe = <ClothingItem>[
  testItem('coat-camel', ClothingCategory.outerwear, minute: 1),
  testItem('jacket-denim', ClothingCategory.outerwear, minute: 2),
  testItem('tee-white', ClothingCategory.top, minute: 3),
  testItem('shirt-blue', ClothingCategory.top, minute: 4),
  testItem('sweater-grey', ClothingCategory.top, minute: 5),
  testItem('jeans-dark', ClothingCategory.bottom, minute: 6),
  testItem('chinos-tan', ClothingCategory.bottom, minute: 7),
  testItem('dress-black', ClothingCategory.dress, minute: 8),
  testItem('sneakers-white', ClothingCategory.shoes, minute: 9),
  testItem('boots-brown', ClothingCategory.shoes, minute: 10),
  testItem('bag-tan', ClothingCategory.accessory, minute: 11),
];

/// The engine's sequence for [wardrobe] and [seed], as the app should show it.
OutfitGenerator fixtureGenerator({
  List<ClothingItem>? wardrobe,
  int seed = fixtureSeed,
}) => SeededOutfitGenerator([
  for (final item in wardrobe ?? fixtureWardrobe)
    WardrobePiece(id: item.id, category: item.category),
], seed: seed);

/// The piece ids of fixture idea [index], in body order.
List<String> fixtureIdea(int index) => fixtureGenerator().ideaAt(index)!.ids;
