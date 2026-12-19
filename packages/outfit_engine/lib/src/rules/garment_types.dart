import 'dart:math' as math;

import 'package:outfit_engine/src/model/clothing_category.dart';

/// An inclusive band on a level scale ([levelLabels] or [warmthLabels]).
final class LevelRange {
  const LevelRange(this.min, this.max);

  final int min;
  final int max;

  /// Levels between the two ranges; 0 when they overlap.
  int gap(LevelRange other) =>
      math.max(0, math.max(min, other.min) - math.min(max, other.max));
}

const levelLabels = ['Active', 'Casual', 'Smart Casual', 'Business', 'Formal'];
const warmthLabels = ['Hot', 'Warm', 'Cool', 'Cold'];

enum GarmentFact {
  collar,
  waist,
  suit,
  denim,
  leather,
  waterproof,
  open,
  needsCollar,
  needsWaist,
}

enum GarmentLength { cropped, regular, short, knee, full, long, hip }

/// The user-picked type, in chip order. Codes are stored: never change one.
enum GarmentType {
  // dart format off
  tShirt(.top, 't-shirt', 'T-Shirt', LevelRange(0, 2), LevelRange(0, 3), .regular),
  tankTop(.top, 'tank-top', 'Tank Top', LevelRange(0, 1), LevelRange(0, 1), .regular),
  cropTop(.top, 'crop-top', 'Crop Top', LevelRange(1, 2), LevelRange(0, 1), .cropped),
  polo(.top, 'polo', 'Polo', LevelRange(1, 3), LevelRange(0, 2), .regular),
  casualShirt(.top, 'casual-shirt', 'Casual Shirt', LevelRange(1, 3), LevelRange(0, 3), .regular, {.collar}),
  dressShirt(.top, 'dress-shirt', 'Dress Shirt', LevelRange(3, 4), LevelRange(0, 3), .regular, {.collar}),
  blouse(.top, 'blouse', 'Blouse', LevelRange(2, 4), LevelRange(0, 2), .regular),
  sweater(.top, 'sweater', 'Sweater', LevelRange(1, 3), LevelRange(2, 3), .regular),
  sweatshirt(.top, 'sweatshirt-or-hoodie', 'Sweatshirt or Hoodie', LevelRange(0, 1), LevelRange(1, 3), .regular),
  sportsTop(.top, 'sports-top', 'Sports Top', LevelRange(0, 0), LevelRange(0, 2), .regular),
  otherTop(.top, 'other', 'Other', LevelRange(1, 2), LevelRange(0, 3), .regular),

  jeans(.bottom, 'jeans', 'Jeans', LevelRange(1, 2), LevelRange(1, 3), .full, {.waist, .denim}),
  chinos(.bottom, 'chinos-or-khakis', 'Chinos or Khakis', LevelRange(1, 3), LevelRange(0, 3), .full, {.waist}),
  dressTrousers(.bottom, 'dress-trousers', 'Dress Trousers', LevelRange(2, 4), LevelRange(0, 3), .full, {.waist}),
  suitTrousers(.bottom, 'suit-trousers', 'Suit Trousers', LevelRange(3, 4), LevelRange(0, 3), .full, {.waist, .suit}),
  shorts(.bottom, 'shorts', 'Shorts', LevelRange(1, 2), LevelRange(0, 1), .short, {.waist}),
  sportsShorts(.bottom, 'sports-shorts', 'Sports Shorts', LevelRange(0, 1), LevelRange(0, 1), .short),
  joggers(.bottom, 'joggers-or-sweatpants', 'Joggers or Sweatpants', LevelRange(0, 1), LevelRange(1, 3), .full),
  leggings(.bottom, 'leggings', 'Leggings', LevelRange(0, 1), LevelRange(0, 3), .full),
  miniSkirt(.bottom, 'mini-skirt', 'Mini Skirt', LevelRange(1, 2), LevelRange(0, 2), .short, {.waist}),
  kneeLengthSkirt(.bottom, 'knee-length-skirt', 'Knee-Length Skirt', LevelRange(1, 3), LevelRange(0, 3), .knee, {.waist}),
  maxiSkirt(.bottom, 'maxi-skirt', 'Maxi Skirt', LevelRange(1, 2), LevelRange(0, 2), .long, {.waist}),
  otherBottom(.bottom, 'other', 'Other', LevelRange(1, 2), LevelRange(0, 3)),

  casualDress(.dress, 'casual-dress', 'Casual Dress', LevelRange(1, 2), LevelRange(0, 2), .knee, {.waist}),
  maxiDress(.dress, 'maxi-dress', 'Maxi Dress', LevelRange(1, 2), LevelRange(0, 1), .long, {.waist}),
  workDress(.dress, 'work-dress', 'Work Dress', LevelRange(2, 3), LevelRange(0, 3), .knee, {.waist}),
  cocktailDress(.dress, 'cocktail-dress', 'Cocktail Dress', LevelRange(3, 4), LevelRange(0, 2), .knee, {.waist}),
  eveningGown(.dress, 'evening-gown', 'Evening Gown', LevelRange(4, 4), LevelRange(0, 2), .long, {.waist}),
  jumpsuit(.dress, 'jumpsuit-or-romper', 'Jumpsuit or Romper', LevelRange(1, 3), LevelRange(0, 2), .long, {.waist}),
  otherDress(.dress, 'other', 'Other', LevelRange(1, 3), LevelRange(0, 3)),

  suitJacket(.outerwear, 'suit-jacket', 'Suit Jacket', LevelRange(3, 4), LevelRange(1, 3), .hip, {.suit}),
  blazer(.outerwear, 'blazer-or-sport-coat', 'Blazer or Sport Coat', LevelRange(2, 4), LevelRange(1, 3), .hip),
  cardigan(.outerwear, 'cardigan', 'Cardigan', LevelRange(1, 3), LevelRange(1, 3), .hip),
  denimJacket(.outerwear, 'denim-jacket', 'Denim Jacket', LevelRange(1, 2), LevelRange(1, 2), .short, {.denim}),
  leatherJacket(.outerwear, 'leather-jacket', 'Leather Jacket', LevelRange(1, 2), LevelRange(1, 2), .short),
  lightJacket(.outerwear, 'light-jacket', 'Light Jacket', LevelRange(0, 2), LevelRange(1, 2), .hip),
  rainJacket(.outerwear, 'rain-jacket', 'Rain Jacket', LevelRange(0, 2), LevelRange(1, 2), .hip, {.waterproof}),
  trenchCoat(.outerwear, 'trench-coat', 'Trench Coat', LevelRange(2, 4), LevelRange(1, 2), .long, {.waterproof}),
  woolCoat(.outerwear, 'wool-coat', 'Wool Coat', LevelRange(2, 4), LevelRange(2, 3), .long),
  puffer(.outerwear, 'puffer-or-parka', 'Puffer or Parka', LevelRange(0, 2), LevelRange(3, 3), .hip),
  otherOuterwear(.outerwear, 'other', 'Other', LevelRange(1, 3), LevelRange(0, 3)),

  dressShoes(.shoes, 'dress-shoes', 'Dress Shoes', LevelRange(3, 4), LevelRange(0, 3), null, {.leather}),
  loafers(.shoes, 'loafers', 'Loafers', LevelRange(2, 4), LevelRange(0, 3), null, {.leather}),
  heels(.shoes, 'heels', 'Heels', LevelRange(2, 4), LevelRange(0, 3)),
  flats(.shoes, 'flats', 'Flats', LevelRange(1, 3), LevelRange(0, 2)),
  boots(.shoes, 'boots', 'Boots', LevelRange(1, 3), LevelRange(2, 3), null, {.leather}),
  sneakers(.shoes, 'sneakers', 'Sneakers', LevelRange(1, 2), LevelRange(0, 3)),
  sportsShoes(.shoes, 'sports-shoes', 'Sports Shoes', LevelRange(0, 1), LevelRange(0, 3)),
  sandals(.shoes, 'sandals', 'Sandals', LevelRange(1, 2), LevelRange(0, 1), null, {.open}),
  flipFlops(.shoes, 'flip-flops-or-slides', 'Flip-Flops or Slides', LevelRange(0, 1), LevelRange(0, 0), null, {.open}),
  otherShoes(.shoes, 'other', 'Other', LevelRange(1, 2), LevelRange(0, 3)),

  belt(.accessory, 'belt', 'Belt', LevelRange(1, 4), LevelRange(0, 3), null, {.leather, .needsWaist}),
  tie(.accessory, 'tie', 'Tie', LevelRange(3, 4), LevelRange(0, 3), null, {.needsCollar}),
  bag(.accessory, 'bag', 'Bag', LevelRange(1, 4), LevelRange(0, 3)),
  cap(.accessory, 'cap-or-beanie', 'Cap or Beanie', LevelRange(0, 1), LevelRange(0, 3)),
  hat(.accessory, 'hat', 'Hat', LevelRange(1, 3), LevelRange(0, 2)),
  scarf(.accessory, 'scarf', 'Scarf', LevelRange(1, 4), LevelRange(1, 3)),
  jewelry(.accessory, 'jewelry-or-watch', 'Jewelry or Watch', LevelRange(1, 4), LevelRange(0, 3)),
  sunglasses(.accessory, 'sunglasses', 'Sunglasses', LevelRange(0, 3), LevelRange(0, 1)),
  otherAccessory(.accessory, 'other', 'Other', LevelRange(1, 3), LevelRange(0, 3));
  // dart format on

  const GarmentType(
    this.category,
    this.code,
    this.label,
    this.level,
    this.warmth, [
    this.length,
    this.facts = const {},
  ]);

  final ClothingCategory category;
  final String code;
  final String label;
  final LevelRange level;
  final LevelRange warmth;
  final GarmentLength? length;
  final Set<GarmentFact> facts;

  bool get isOther => code == 'other';

  /// Null for an unknown code or another category's code: the piece is untyped.
  static GarmentType? lookup(ClothingCategory category, String? code) => values
      .where((type) => type.category == category && type.code == code)
      .firstOrNull;

  static List<GarmentType> of(ClothingCategory category) => [
    for (final type in values)
      if (type.category == category) type,
  ];
}
