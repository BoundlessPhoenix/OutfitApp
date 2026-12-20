import 'package:outfit_engine/src/model/clothing_category.dart';
import 'package:outfit_engine/src/rules/garment_types.dart';
import 'package:outfit_engine/src/rules/palette.dart';

/// Every rule, in the order explanations list them: the poor rules first.
enum StyleRule {
  // dart format off
  formalityClash.poor('formality.clash', 'The {a} is far dressier than the {b}.', 'The {a} are far dressier than the {b}.'),
  warmthClash.poor('warmth.clash', 'The {a} is for much colder weather than the {b}.', 'The {a} are for much colder weather than the {b}.'),
  colorClash.poor('color.clash', 'The {a} clashes with the {b}.', 'The {a} clash with the {b}.'),
  occasionOff.poor('occasion.off', "The {a} doesn't suit the occasion.", "The {a} don't suit the occasion."),

  formalityShared('formality.shared', 4, 'Everything is {x}.'),
  formalityStretch('formality.stretch', -4, 'The {a} is dressier than the {b}.', 'The {a} are dressier than the {b}.'),
  warmthStretch('warmth.stretch', -3, 'The {a} is for colder weather than the {b}.', 'The {a} are for colder weather than the {b}.'),
  suitMatched('suit.matched', 3, 'A matching suit.'),
  suitMismatched('suit.mismatched', -6, "The suit pieces don't match."),
  suitOrphan('suit.orphan', -4, 'The suit jacket needs its trousers.'),
  tieCompletes('tie.completes', 3, 'The tie finishes the look.'),
  allNeutrals('color.count', 4, 'All neutrals.'),
  oneColor('color.count', 4, 'One color with neutrals.'),
  tooManyColors('color.count', -5, 'Too many colors.'),
  farTooManyColors('color.count', -10, 'Far too many colors.'),
  colorClashMinor('color.clashMinor', -8, 'The {a} clashes with the {b}.', 'The {a} clash with the {b}.'),
  colorBrights('color.brights', -6, 'The {a} and the {b} compete.'),
  colorNearMiss('color.nearMiss', -2, 'The {a} and the {b} are almost the same white.'),
  colorTonal('color.tonal', 3, 'Tonal {x}s.'),
  colorContrast('color.contrast', 1, 'The top and bottoms contrast.'),
  colorContrastStrong('color.contrast', 2, 'The top and bottoms contrast.'),
  colorEcho('color.echo', 2, 'The {a} picks up the {b}.', 'The {a} pick up the {b}.'),
  patternOne('pattern.one', 1, 'One pattern, the rest solid.'),
  patternTwo('pattern.two', -4, 'Two patterns compete.'),
  denimSameWash('denim.sameWash', -3, 'The denim washes are too alike.'),
  leatherMatch('leather.match', 2, 'The belt matches the shoes.'),
  leatherClash('leather.clash', -4, "The belt and shoes don't match."),
  cropBalance('length.cropBalance', 2, 'The cropped top balances the {b}.'),
  shortOverLong('length.shortOverLong', 2, 'The short jacket balances the {b}.'),
  occasionFit('occasion.fit', 6, 'Right for the occasion.'),
  occasionStretch('occasion.stretch', -6, 'The {a} is a stretch for the occasion.', 'The {a} are a stretch for the occasion.'),
  occasionShoes('occasion.shoes', 1, 'The {a} suit the occasion.'),
  occasionShoesExact('occasion.shoes', 2, 'The {a} suit the occasion.'),
  // These four take their points from the Occasion row.
  occasionLoud('occasion.loud', 0, 'The {a} is loud for the occasion.', 'The {a} are loud for the occasion.'),
  occasionWaterproof('occasion.waterproof', 0, 'The {a} keeps the rain off.', 'The {a} keep the rain off.'),
  occasionBoots('occasion.boots', 0, 'The {a} suits wet streets.', 'The {a} suit wet streets.'),
  occasionOpenShoes('occasion.openShoes', 0, 'The {a} will get wet.');
  // dart format on

  const StyleRule(this.id, this.points, this.text, [this.plural])
    : poor = false;

  /// Puts the idea in the poor tier, ranked after every acceptable idea.
  const StyleRule.poor(this.id, this.text, [this.plural])
    : points = -10,
      poor = true;

  final String id;
  final int points;
  final String text;

  /// The sentence when `{a}` is plural ("The navy jeans are ...").
  final String? plural;
  final bool poor;
}

/// `color.count` by the number of non-neutral color families.
const colorCountRules = [
  StyleRule.allNeutrals,
  StyleRule.oneColor,
  null,
  StyleRule.tooManyColors,
  StyleRule.farTooManyColors,
];

/// A non-main color counts toward `color.count` from this share (basis points).
const countedShare = 1500;

/// Main colors that clash, in either order.
const clashPairs = [
  (PaletteColor.red, PaletteColor.pink),
  (PaletteColor.red, PaletteColor.hotPink),
];

/// Main colors that are almost, but not quite, the same.
const nearMissPairs = [(PaletteColor.white, PaletteColor.cream)];

/// How a sentence names an Other piece.
String categoryNoun(ClothingCategory category) => switch (category) {
  ClothingCategory.outerwear => 'outerwear',
  ClothingCategory.top => 'top',
  ClothingCategory.dress => 'dress',
  ClothingCategory.bottom => 'bottoms',
  ClothingCategory.shoes => 'shoes',
  ClothingCategory.accessory => 'accessory',
};

/// Types named in the plural ("the navy jeans are").
const pluralTypes = {
  GarmentType.jeans,
  GarmentType.chinos,
  GarmentType.dressTrousers,
  GarmentType.suitTrousers,
  GarmentType.shorts,
  GarmentType.sportsShorts,
  GarmentType.joggers,
  GarmentType.leggings,
  GarmentType.otherBottom,
  GarmentType.dressShoes,
  GarmentType.loafers,
  GarmentType.heels,
  GarmentType.flats,
  GarmentType.boots,
  GarmentType.sneakers,
  GarmentType.sportsShoes,
  GarmentType.sandals,
  GarmentType.flipFlops,
  GarmentType.otherShoes,
  GarmentType.sunglasses,
};

// Ranking limits.
const keptBases = 300;
const triedShoes = 3;
const triedOptionals = 2;
const keptPerBase = 2;
const spreadWindow = 3;

/// Spread penalty for a top, bottoms or dress look seen in the window.
const repeatedMainLook = 3;

/// Spread penalty for a shoes, outerwear or accessory look seen in the window.
const repeatedOtherLook = 1;
