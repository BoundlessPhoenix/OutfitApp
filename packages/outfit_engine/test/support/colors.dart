import 'dart:math' as math;

import 'package:outfit_engine/outfit_engine.dart';

/// A point well inside each color's naming region: L and C x1000, hue degrees.
const samples = <PaletteColor, (int, int, int)>{
  PaletteColor.white: (950, 0, 0),
  PaletteColor.lightGray: (715, 0, 0),
  PaletteColor.gray: (550, 0, 0),
  PaletteColor.charcoal: (390, 0, 0),
  PaletteColor.black: (200, 0, 0),
  PaletteColor.cream: (920, 30, 85),
  PaletteColor.beige: (780, 35, 80),
  PaletteColor.taupe: (550, 25, 60),
  PaletteColor.khaki: (640, 70, 90),
  PaletteColor.tan: (620, 45, 60),
  PaletteColor.brown: (450, 45, 55),
  PaletteColor.darkBrown: (300, 70, 55),
  PaletteColor.lightBlue: (800, 70, 250),
  PaletteColor.denim: (520, 60, 255),
  PaletteColor.blue: (520, 180, 262),
  PaletteColor.navy: (300, 60, 260),
  PaletteColor.sage: (700, 45, 145),
  PaletteColor.mint: (850, 100, 150),
  PaletteColor.olive: (450, 80, 105),
  PaletteColor.green: (600, 150, 145),
  PaletteColor.darkGreen: (350, 100, 150),
  PaletteColor.aqua: (800, 90, 200),
  PaletteColor.teal: (550, 100, 200),
  PaletteColor.slate: (550, 30, 210),
  PaletteColor.red: (600, 200, 25),
  PaletteColor.burgundy: (330, 120, 5),
  PaletteColor.pink: (750, 100, 355),
  PaletteColor.hotPink: (600, 200, 355),
  PaletteColor.coral: (700, 120, 42),
  PaletteColor.peach: (850, 80, 60),
  PaletteColor.orange: (700, 160, 55),
  PaletteColor.rust: (500, 120, 50),
  PaletteColor.yellow: (880, 150, 100),
  PaletteColor.mustard: (650, 130, 85),
  PaletteColor.lavender: (780, 80, 305),
  PaletteColor.purple: (500, 150, 305),
  PaletteColor.plum: (350, 80, 320),
};

MeasuredColor sampleOf(PaletteColor color, {int share = 10000}) {
  final (l, c, h) = samples[color]!;
  final radians = h * math.pi / 180;
  return MeasuredColor(
    l: l * 4096 ~/ 1000,
    a: (c * 4.096 * math.cos(radians)).round(),
    b: (c * 4.096 * math.sin(radians)).round(),
    share: share,
  );
}

PieceAnalysis analysisOf(
  List<MeasuredColor> colors, {
  int edge = 300,
  int strong = 100,
  int fragmentation = 100,
}) => PieceAnalysis(
  colors: colors,
  edge: edge,
  strong: strong,
  fragmentation: fragmentation,
  aspect: 150,
  twoRun: 5000,
  legs: 5000,
  p3: false,
);
