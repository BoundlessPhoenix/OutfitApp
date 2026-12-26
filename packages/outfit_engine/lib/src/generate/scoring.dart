import 'dart:math' as math;

import 'package:outfit_engine/src/generate/outfit_idea.dart';
import 'package:outfit_engine/src/generate/wardrobe_piece.dart';
import 'package:outfit_engine/src/model/clothing_category.dart';
import 'package:outfit_engine/src/model/piece_analysis.dart';
import 'package:outfit_engine/src/rules/garment_types.dart';
import 'package:outfit_engine/src/rules/measurements.dart';
import 'package:outfit_engine/src/rules/occasions.dart';
import 'package:outfit_engine/src/rules/palette.dart';
import 'package:outfit_engine/src/rules/style_rules.dart';

/// What the rules read about one piece, worked out once per ranking.
final class Profile {
  Profile(this.piece, this.index, Occasion occasion)
    : gap = _gap(piece.type, occasion);

  final WardrobePiece piece;

  /// Rank in id order.
  final int index;

  /// Dress levels between the piece and the occasion.
  final int gap;

  late final List<({PaletteColor name, MeasuredColor color})> _colors =
      switch (piece.analysis) {
        final analysis? => namedColors(analysis),
        null => const [],
      };

  /// Null when the piece's colors are unknown.
  late final PaletteColor? main = _colors.firstOrNull?.name;
  late final PaletteColor? second = _colors.length > 1 ? _colors[1].name : null;

  /// The families of the counted non-neutral colors, one bit each.
  late final int families = _countedFamilies();

  late final bool patterned = switch (piece.analysis) {
    final analysis? => patternOf(analysis) == PatternLevel.patterned,
    null => false,
  };

  GarmentType get type => piece.type;
  ClothingCategory get category => piece.type.category;

  bool get isMain =>
      category != ClothingCategory.shoes &&
      category != ClothingCategory.accessory;

  late final int _facts = piece.type.facts.fold(
    0,
    (bits, fact) => bits | 1 << fact.index,
  );

  bool has(GarmentFact fact) => _facts & 1 << fact.index != 0;

  bool sameLook(Profile other) => other.type == type && other.main == main;

  /// "navy polo"; an Other piece goes by its category ("navy top").
  String get name {
    final noun = type.isOther ? categoryNoun(category) : type.label;
    final color = main;
    return (color == null ? noun : '${color.label} $noun').toLowerCase();
  }

  static int _gap(GarmentType type, Occasion occasion) {
    final gap = type.level.gap(occasion.level);
    // A short bottom below the occasion is off, never just a stretch.
    return type.category == ClothingCategory.bottom &&
            type.length == GarmentLength.short &&
            type.level.max < occasion.level.min
        ? gap + 1
        : gap;
  }

  int _countedFamilies() {
    var bits = 0;
    for (final (i, color) in _colors.indexed) {
      if ((i == 0 || color.color.share >= countedShare) &&
          !color.name.neutral) {
        bits |= 1 << color.name.family.index;
      }
    }
    return bits;
  }
}

/// The points and poor firings so far; when explaining, also every firing.
final class Tally {
  Tally({bool explain = false})
    : _fired = explain
          ? [for (final _ in StyleRule.values) <Contribution>[]]
          : null;

  /// One list per rule, so contributions come out in rule order.
  final List<List<Contribution>>? _fired;
  int points = 0;
  int poor = 0;

  List<Contribution> get contributions => [
    for (final firings in _fired!) ...firings,
  ];

  void fire(
    StyleRule rule, {
    Profile? a,
    Profile? b,
    String x = '',
    int? points,
  }) {
    final p = points ?? rule.points;
    this.points += p;
    if (rule.poor) poor++;
    _fired?[rule.index].add(Contribution(rule.id, p, _sentence(rule, a, b, x)));
  }

  static String _sentence(StyleRule rule, Profile? a, Profile? b, String x) =>
      ((a != null && pluralTypes.contains(a.type) ? rule.plural : null) ??
              rule.text)
          .replaceAll('{a}', a?.name ?? '')
          .replaceAll('{b}', b?.name ?? '')
          .replaceAll('{x}', x.toLowerCase());
}

/// Scores [pieces], in body order, with the sentence of every firing.
OutfitIdea explain(List<Profile> pieces, Occasion occasion) {
  final t = Tally(explain: true);
  for (var i = 0; i < pieces.length; i++) {
    for (var j = i + 1; j < pieces.length; j++) {
      pairRules(pieces[i], pieces[j], t);
    }
  }
  outfitRules(pieces, occasion, t);
  return OutfitIdea(
    [for (final profile in pieces) profile.piece],
    score: t.points,
    poor: t.poor > 0,
    contributions: t.contributions,
  );
}

/// The rules between two pieces of an outfit, [a] first in body order.
void pairRules(Profile a, Profile b, Tally t) {
  final levels = a.type.level.gap(b.type.level);
  if (levels > 0) {
    final (dressier, other) = a.type.level.min > b.type.level.min
        ? (a, b)
        : (b, a);
    t.fire(
      levels > 1 ? StyleRule.formalityClash : StyleRule.formalityStretch,
      a: dressier,
      b: other,
    );
  }
  final warmth = a.type.warmth.gap(b.type.warmth);
  if (warmth > 0) {
    final (colder, other) = a.type.warmth.min > b.type.warmth.min
        ? (a, b)
        : (b, a);
    t.fire(
      warmth > 1 ? StyleRule.warmthClash : StyleRule.warmthStretch,
      a: colder,
      b: other,
    );
  }
  if (a.has(GarmentFact.shirt) && b.has(GarmentFact.athletic)) {
    t.fire(StyleRule.athleticClash, a: a, b: b);
  }
  if (a.type.length == GarmentLength.cropped &&
      b.category == ClothingCategory.bottom &&
      const {
        GarmentLength.knee,
        GarmentLength.full,
        GarmentLength.long,
      }.contains(b.type.length)) {
    t.fire(StyleRule.cropBalance, a: a, b: b);
  }
  if (a.category == ClothingCategory.outerwear &&
      a.type.length == GarmentLength.short &&
      b.type.length == GarmentLength.long) {
    t.fire(StyleRule.shortOverLong, a: a, b: b);
  }

  final x = a.main;
  final y = b.main;
  if (x == null || y == null) return;
  final bothMain = a.isMain && b.isMain;
  final sameShade = x.family == y.family && x.band == y.band;
  if (_isPair(clashPairs, x, y)) {
    t.fire(
      bothMain ? StyleRule.colorClash : StyleRule.colorClashMinor,
      a: a,
      b: b,
    );
  }
  if (x.bright && y.bright && x.family != y.family) {
    t.fire(StyleRule.colorBrights, a: a, b: b);
  }
  if (bothMain && _isPair(nearMissPairs, x, y)) {
    t.fire(StyleRule.colorNearMiss, a: a, b: b);
  }
  if (a.has(GarmentFact.suit) && b.has(GarmentFact.suit)) {
    t.fire(sameShade ? StyleRule.suitMatched : StyleRule.suitMismatched);
  }
  if (a.category == ClothingCategory.top &&
      b.category == ClothingCategory.bottom) {
    final bands = (x.band.index - y.band.index).abs();
    if (bands > 0) {
      t.fire(
        bands == 1 ? StyleRule.colorContrast : StyleRule.colorContrastStrong,
      );
    }
  }
  if (a.has(GarmentFact.denim) &&
      b.has(GarmentFact.denim) &&
      x.band == y.band) {
    t.fire(StyleRule.denimSameWash);
  }
  if (a.has(GarmentFact.leather) && b.has(GarmentFact.leather)) {
    if (sameShade) {
      t.fire(StyleRule.leatherMatch);
    } else if (_blackOverBrown(x, y) || _blackOverBrown(y, x)) {
      t.fire(StyleRule.leatherClash);
    }
  }
}

/// The rules that read one piece alone.
void soloRules(Profile p, Occasion occasion, Tally t) {
  if (p.type == GarmentType.tie) t.fire(StyleRule.tieCompletes);
  final color = p.main;
  // Bottoms and dresses are loud in any color but a neutral.
  if (occasion.loud != 0 &&
      p.isMain &&
      (p.patterned ||
          (color != null &&
              (p.category == ClothingCategory.bottom ||
                      p.category == ClothingCategory.dress
                  ? !color.neutral
                  : color.bright)))) {
    t.fire(StyleRule.occasionLoud, a: p, points: occasion.loud);
  }
  if (occasion.waterproof != 0 && p.has(GarmentFact.waterproof)) {
    t.fire(StyleRule.occasionWaterproof, a: p, points: occasion.waterproof);
  }
  if (occasion.boots != 0 && p.type == GarmentType.boots) {
    t.fire(StyleRule.occasionBoots, a: p, points: occasion.boots);
  }
  if (occasion.openShoes != 0 && p.has(GarmentFact.open)) {
    t.fire(StyleRule.occasionOpenShoes, a: p, points: occasion.openShoes);
  }
  if (p.category == ClothingCategory.shoes) {
    // Levels between the ends of the shoes' dress range and the occasion's.
    final off =
        (p.type.level.min - occasion.level.min).abs() +
        (p.type.level.max - occasion.level.max).abs();
    if (off == 0) t.fire(StyleRule.occasionShoesExact, a: p);
    if (off == 1) t.fire(StyleRule.occasionShoes, a: p);
  }
}

/// The rules that read the whole outfit, [pieces] in body order.
void outfitRules(List<Profile> pieces, Occasion occasion, Tally t) {
  var low = 0;
  var high = levelLabels.length - 1;
  var families = 0;
  var colorsKnown = false;
  var patterns = 0;
  var suitJacket = false;
  var suitTrousers = false;
  var farthest = pieces.first;
  for (final p in pieces) {
    soloRules(p, occasion, t);
    low = math.max(low, p.type.level.min);
    high = math.min(high, p.type.level.max);
    families |= p.families;
    if (p.isMain && p.main != null) colorsKnown = true;
    if (p.patterned) patterns++;
    if (p.gap > farthest.gap) farthest = p;
    if (p.has(GarmentFact.suit)) {
      if (p.category == ClothingCategory.outerwear) {
        suitJacket = true;
      } else {
        suitTrousers = true;
      }
    }
  }
  if (low <= high) {
    // Of the shared levels, the one nearest the occasion.
    final level = math.min(high, math.max(low, occasion.level.min));
    t.fire(StyleRule.formalityShared, x: levelLabels[level]);
  }
  if (suitJacket && !suitTrousers) t.fire(StyleRule.suitOrphan);
  if (colorsKnown) {
    var count = 0;
    for (; families != 0; families &= families - 1) {
      count++;
    }
    final rule = colorCountRules[math.min(count, colorCountRules.length - 1)];
    if (rule != null) t.fire(rule);
  }
  _tonal(pieces, t);
  _echo(pieces, t);
  if (patterns == 1) t.fire(StyleRule.patternOne);
  if (patterns > 1) t.fire(StyleRule.patternTwo);
  switch (farthest.gap) {
    case 0:
      t.fire(StyleRule.occasionFit);
    case 1:
      // Every main piece too casual for the occasion counts.
      for (final p in pieces) {
        if (identical(p, farthest) ||
            p.isMain && p.type.level.max < occasion.level.min) {
          t.fire(StyleRule.occasionStretch, a: p);
        }
      }
    default:
      t.fire(StyleRule.occasionOff, a: farthest);
  }
}

void _tonal(List<Profile> pieces, Tally t) {
  for (var i = 0; i < pieces.length; i++) {
    final x = pieces[i].main;
    if (!pieces[i].isMain || x == null || x.family == ColorFamily.achromatic) {
      continue;
    }
    for (var j = i + 1; j < pieces.length; j++) {
      final y = pieces[j].main;
      if (pieces[j].isMain &&
          y != null &&
          y.family == x.family &&
          y.band != x.band) {
        t.fire(StyleRule.colorTonal, x: x.family.name);
        return;
      }
    }
  }
}

void _echo(List<Profile> pieces, Tally t) {
  for (final p in pieces) {
    final second = p.second;
    if (!p.patterned || second == null) continue;
    for (final q in pieces) {
      final main = q.main;
      if (!identical(p, q) &&
          main != null &&
          main.family == second.family &&
          main.band == second.band) {
        t.fire(StyleRule.colorEcho, a: p, b: q);
        return;
      }
    }
  }
}

bool _isPair(
  List<(PaletteColor, PaletteColor)> pairs,
  PaletteColor x,
  PaletteColor y,
) {
  for (final (p, q) in pairs) {
    if ((p == x && q == y) || (p == y && q == x)) return true;
  }
  return false;
}

bool _blackOverBrown(PaletteColor x, PaletteColor y) =>
    (x == PaletteColor.black || x == PaletteColor.charcoal) &&
    y.family == ColorFamily.brown;
