import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_engine/outfit_engine.dart';

import 'test_app.dart';

ClothingItem _typed(String id, GarmentType type, int minute) =>
    testItem(id, type.category, type: type, minute: minute);

/// A small typed wardrobe, not analyzed: every category, a dress, and more than one top, bottom and shoe.
final fixtureWardrobe = <ClothingItem>[
  _typed('coat-camel', GarmentType.trenchCoat, 1),
  _typed('jacket-denim', GarmentType.denimJacket, 2),
  _typed('tee-white', GarmentType.tShirt, 3),
  _typed('shirt-blue', GarmentType.dressShirt, 4),
  _typed('sweater-grey', GarmentType.sweater, 5),
  _typed('jeans-dark', GarmentType.jeans, 6),
  _typed('chinos-tan', GarmentType.chinos, 7),
  _typed('dress-black', GarmentType.maxiDress, 8),
  _typed('sneakers-white', GarmentType.sneakers, 9),
  _typed('boots-brown', GarmentType.boots, 10),
  _typed('bag-tan', GarmentType.bag, 11),
];

/// The engine's ranking of [wardrobe]'s typed pieces, as the deck should page it.
OutfitRanking fixtureRanking({
  List<ClothingItem>? wardrobe,
  Occasion occasion = Occasion.everyday,
}) => OutfitRanking([
  for (final item in wardrobe ?? fixtureWardrobe)
    if (item.type case final type?)
      WardrobePiece(id: item.id, type: type, analysis: item.analysis),
], occasion);

/// The piece ids of fixture idea [index], in body order.
List<String> fixtureIdea(int index, {Occasion occasion = Occasion.everyday}) =>
    fixtureRanking(occasion: occasion).ideaAt(index)!.ids;
