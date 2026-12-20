import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

import 'support/colors.dart';

PaletteColor nameOf(int l, int a, int b) =>
    namedColors(analysisOf([MeasuredColor(l: l, a: a, b: b, share: 10000)]))
        .single
        .name;

PieceAnalysis measures({
  int edge = 0,
  int strong = 0,
  int fragmentation = 0,
  int aspect = 0,
  int twoRun = 0,
  int legs = 0,
}) => PieceAnalysis(
  colors: const [],
  edge: edge,
  strong: strong,
  fragmentation: fragmentation,
  aspect: aspect,
  twoRun: twoRun,
  legs: legs,
  p3: false,
);

void main() {
  test('every sample point names back to its own color', () {
    expect([
      for (final color in PaletteColor.values)
        namedColors(analysisOf([sampleOf(color)])).single.name,
    ], PaletteColor.values);
  });

  test('every OKLab point gets a name', () {
    final seen = <PaletteColor>{};
    for (var l = 0; l <= 4096; l += 128) {
      for (var a = -1600; a <= 1600; a += 40) {
        for (var b = -1600; b <= 1600; b += 40) {
          seen.add(nameOf(l, a, b));
        }
      }
    }
    expect(seen, hasLength(PaletteColor.values.length));
  });

  test('boundaries: navy vs black, khaki vs brown, white vs light gray', () {
    // Dark blues need C 0.014 to leave the neutrals (C x1000 = 14 vs 13).
    expect(nameOf(1229, -10, -59), PaletteColor.navy);
    expect(nameOf(1229, -10, -54), PaletteColor.black);
    // Khaki starts at L 0.560 (L x1000 = 560 vs 559).
    expect(nameOf(2294, 0, 246), PaletteColor.khaki);
    expect(nameOf(2293, 0, 246), PaletteColor.brown);
    // White starts at L 0.780.
    expect(nameOf(3195, 0, 0), PaletteColor.white);
    expect(nameOf(3194, 0, 0), PaletteColor.lightGray);
  });

  test('equal names merge into share-weighted means, biggest share first', () {
    final named = namedColors(
      analysisOf(const [
        MeasuredColor(l: 3891, a: 0, b: 0, share: 2000),
        MeasuredColor(l: 1229, a: -10, b: -59, share: 6000),
        MeasuredColor(l: 1300, a: -12, b: -70, share: 2000),
      ]),
    );
    expect(
      [for (final c in named) c.name],
      [PaletteColor.navy, PaletteColor.white],
    );
    expect(
      named.first.color,
      const MeasuredColor(l: 1246, a: -10, b: -61, share: 8000),
    );
  });

  test('equal shares keep palette order', () {
    final named = namedColors(
      analysisOf(const [
        MeasuredColor(l: 819, a: 0, b: 0, share: 5000),
        MeasuredColor(l: 3891, a: 0, b: 0, share: 5000),
      ]),
    );
    expect(
      [for (final c in named) c.name],
      [PaletteColor.white, PaletteColor.black],
    );
  });

  test('pattern level thresholds', () {
    expect(patternOf(measures(strong: 1000)), PatternLevel.patterned);
    expect(patternOf(measures(strong: 399, edge: 1499)), PatternLevel.solid);
    expect(patternOf(measures(edge: 1500)), PatternLevel.mixed);
    expect(patternOf(measures(strong: 400)), PatternLevel.mixed);
    expect(
      patternOf(measures(strong: 400, fragmentation: 800)),
      PatternLevel.patterned,
    );
  });

  test('bottom shape thresholds', () {
    expect(bottomShapeOf(measures(twoRun: 1199, legs: 999)), BottomShape.skirt);
    expect(
      bottomShapeOf(measures(twoRun: 1200, aspect: 110)),
      BottomShape.fullLength,
    );
    expect(
      bottomShapeOf(measures(legs: 1000, aspect: 109)),
      BottomShape.shorts,
    );
  });
}
