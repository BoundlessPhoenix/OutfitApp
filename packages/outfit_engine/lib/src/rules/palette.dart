import 'package:outfit_engine/src/color/oklab_math.dart';
import 'package:outfit_engine/src/model/piece_analysis.dart';

enum ColorFamily {
  achromatic,
  brown,
  blue,
  green,
  teal,
  red,
  pink,
  orange,
  yellow,
  purple,
}

/// Lightness band; rules compare indexes (light 0, mid 1, dark 2).
enum ColorBand { light, mid, dark }

/// The names a measured color can get.
enum PaletteColor {
  // dart format off
  white('White', .achromatic, .light, neutral: true),
  lightGray('Light Gray', .achromatic, .light, neutral: true),
  gray('Gray', .achromatic, .mid, neutral: true),
  charcoal('Charcoal', .achromatic, .dark, neutral: true),
  black('Black', .achromatic, .dark, neutral: true),
  cream('Cream', .brown, .light, neutral: true),
  beige('Beige', .brown, .light, neutral: true),
  taupe('Taupe', .brown, .mid, neutral: true),
  khaki('Khaki', .brown, .mid, neutral: true),
  tan('Tan', .brown, .mid, neutral: true),
  brown('Brown', .brown, .mid, neutral: true),
  darkBrown('Dark Brown', .brown, .dark, neutral: true),
  lightBlue('Light Blue', .blue, .light),
  denim('Denim', .blue, .mid, neutral: true),
  blue('Blue', .blue, .mid, bright: true),
  navy('Navy', .blue, .dark, neutral: true),
  sage('Sage', .green, .light),
  mint('Mint', .green, .light),
  olive('Olive', .green, .mid, neutral: true),
  green('Green', .green, .mid, bright: true),
  darkGreen('Dark Green', .green, .dark),
  aqua('Aqua', .teal, .light),
  teal('Teal', .teal, .mid),
  slate('Slate', .teal, .mid, neutral: true),
  red('Red', .red, .mid, bright: true),
  burgundy('Burgundy', .red, .dark),
  pink('Pink', .pink, .light),
  hotPink('Hot Pink', .pink, .mid, bright: true),
  coral('Coral', .orange, .light, bright: true),
  peach('Peach', .orange, .light),
  orange('Orange', .orange, .mid, bright: true),
  rust('Rust', .orange, .mid),
  yellow('Yellow', .yellow, .light, bright: true),
  mustard('Mustard', .yellow, .mid),
  lavender('Lavender', .purple, .light),
  purple('Purple', .purple, .mid, bright: true),
  plum('Plum', .purple, .dark);
  // dart format on

  const PaletteColor(
    this.label,
    this.family,
    this.band, {
    this.bright = false,
    this.neutral = false,
  });

  final String label;
  final ColorFamily family;
  final ColorBand band;
  final bool bright;

  /// Goes with anything and isn't counted as a color.
  final bool neutral;
}

/// [analysis]'s colors by name, biggest share first. Equal names merge: shares
/// add, and l, a and b are share-weighted means.
List<({PaletteColor name, MeasuredColor color})> namedColors(
  PieceAnalysis analysis,
) {
  final colors = analysis.colors;
  final names = [for (final color in colors) _nameOf(color)];
  return [
    for (var i = 0; i < colors.length; i++)
      if (names.indexOf(names[i]) == i)
        (
          name: names[i],
          color: _merge([
            for (var j = i; j < colors.length; j++)
              if (names[j] == names[i]) colors[j],
          ]),
        ),
  ]..sort(
    (x, y) => x.color.share != y.color.share
        ? y.color.share - x.color.share
        : x.name.index - y.name.index,
  );
}

MeasuredColor _merge(List<MeasuredColor> colors) {
  var share = 0, l = 0, a = 0, b = 0;
  for (final color in colors) {
    share += color.share;
    l += color.l * color.share;
    a += color.a * color.share;
    b += color.b * color.share;
  }
  return MeasuredColor(
    l: l ~/ share,
    a: a ~/ share,
    b: b ~/ share,
    share: share,
  );
}

PaletteColor _nameOf(MeasuredColor color) {
  final h = hue100(color.a, color.b) ~/ 100;
  final c = isqrt(color.a * color.a + color.b * color.b) * 1000 ~/ 4096;
  final l = color.l * 1000 ~/ 4096;
  final rows = c < (h >= 230 && h < 290 ? 14 : 20)
      ? _neutrals
      : _bands.firstWhere((band) => band.contains(h)).rows;
  return rows.firstWhere((row) => row.matches(h, c, l)).color;
}

const _any = 1 << 30;

/// [color] when h (degrees) and C and L (x1000) are in its half-open ranges.
final class _Name {
  const _Name(
    this.color, {
    this.h0 = 0,
    this.h1 = 360,
    this.c0 = 0,
    this.c1 = _any,
    this.l0 = 0,
    this.l1 = _any,
  });

  final PaletteColor color;
  final int h0, h1, c0, c1, l0, l1;

  bool matches(int h, int c, int l) =>
      h >= h0 && h < h1 && c >= c0 && c < c1 && l >= l0 && l < l1;
}

/// A hue band, wrapping past 360. Its last row matches everything left.
final class _Band {
  const _Band(this.h0, this.h1, this.rows);

  final int h0, h1;
  final List<_Name> rows;

  bool contains(int h) => h0 < h1 ? h >= h0 && h < h1 : h >= h0 || h < h1;
}

// Naming table v3 (image analysis research); the first matching row wins.
// Neutral: C < 20, or C < 14 for blues (h 230-290), which read as tinted sooner.
const _neutrals = [
  _Name(.black, l1: 330),
  _Name(.charcoal, l1: 450),
  _Name(.gray, l1: 650),
  _Name(.lightGray, l1: 780),
  _Name(.white),
];

const _bands = [
  _Band(345, 12, [
    _Name(.plum, c1: 60, l1: 550),
    _Name(.burgundy, l1: 400),
    _Name(.hotPink, c0: 150),
    _Name(.pink),
  ]),
  _Band(12, 30, [
    _Name(.burgundy, c0: 60, l1: 400),
    _Name(.brown, c1: 60, l1: 650),
    _Name(.pink, c1: 130, l0: 700),
    _Name(.red, c0: 60),
    _Name(.pink),
  ]),
  _Band(30, 70, [
    _Name(.pink, h1: 40, c0: 35, c1: 130, l0: 680),
    _Name(.orange, h0: 38, c0: 140, l0: 550),
    _Name(.cream, c1: 60, l0: 860),
    _Name(.beige, c1: 60, l0: 700),
    _Name(.taupe, c1: 30, l0: 420),
    _Name(.tan, c1: 60, l0: 560),
    _Name(.brown, c1: 60, l0: 380),
    _Name(.darkBrown, c1: 90, l1: 380),
    _Name(.coral, h1: 45, c0: 90, l0: 640),
    _Name(.rust, c0: 90, l1: 640),
    _Name(.brown, l1: 600),
    _Name(.peach, l0: 790),
    _Name(.orange, h0: 45, c0: 110),
    _Name(.tan),
  ]),
  _Band(70, 115, [
    _Name(.cream, c1: 60, l0: 860),
    _Name(.beige, c1: 50, l0: 700),
    _Name(.khaki, c1: 90, l0: 560),
    _Name(.olive, h0: 95, c1: 110, l1: 560),
    _Name(.taupe, h1: 95, c1: 40, l0: 420),
    _Name(.brown, h1: 95, c1: 110, l1: 560),
    _Name(.yellow, l0: 820),
    _Name(.mustard, l0: 560),
    _Name(.olive),
  ]),
  _Band(115, 175, [
    _Name(.sage, c1: 55, l0: 600),
    _Name(.olive, h1: 140, c1: 70, l1: 600),
    _Name(.darkGreen, l1: 430),
    _Name(.mint, l0: 790),
    _Name(.green),
  ]),
  _Band(175, 230, [_Name(.slate, c1: 40), _Name(.aqua, l0: 700), _Name(.teal)]),
  _Band(230, 290, [
    _Name(.navy, c1: 90, l1: 400),
    _Name(.denim, c1: 80, l1: 700),
    _Name(.lightBlue, l0: 700),
    _Name(.blue),
  ]),
  _Band(290, 345, [
    _Name(.plum, l1: 420),
    _Name(.lavender, h1: 330, l0: 700),
    _Name(.purple, h1: 330),
    _Name(.hotPink, c0: 150),
    _Name(.pink),
  ]),
];
