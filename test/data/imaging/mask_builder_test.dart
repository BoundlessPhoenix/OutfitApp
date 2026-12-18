import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/imaging/background_model.dart';
import 'package:outfit_app/data/imaging/cutout_params.dart';
import 'package:outfit_app/data/imaging/cutout_status.dart';
import 'package:outfit_app/data/imaging/mask_builder.dart';

/// A mask from rows of '#' (1) and '.' (0).
Uint8List _mask(List<String> rows) => Uint8List.fromList([
  for (final row in rows)
    for (final c in row.split('')) c == '#' ? 1 : 0,
]);

List<String> _rows(Uint8List mask, int width) => [
  for (var y = 0; y < mask.length ~/ width; y++)
    [for (var x = 0; x < width; x++) mask[y * width + x] == 1 ? '#' : '.']
        .join(),
];

Int32List _histogram(Map<int, int> counts) {
  final h = Int32List(256);
  counts.forEach((v, n) => h[v] = n);
  return h;
}

const _floor = BackgroundColor(
  y: 40,
  cb: 128,
  cr: 128,
  r: 40,
  g: 40,
  b: 40,
  segments: 16,
  shadowTolerance: 12,
);

/// A 100x80 Y'CbCr image of the floor with luma [lumaAt] where it isn't null.
Uint8List _ycc(int? Function(int x, int y) lumaAt) {
  final out = Uint8List(100 * 80 * 3);
  for (var y = 0; y < 80; y++) {
    for (var x = 0; x < 100; x++) {
      final p = (y * 100 + x) * 3;
      out[p] = lumaAt(x, y) ?? 40;
      out[p + 1] = 128;
      out[p + 2] = 128;
    }
  }
  return out;
}

MaskResult _build(
  int? Function(int x, int y) lumaAt, [
  CutoutParams params = const CutoutParams(),
]) => buildMask(_ycc(lumaAt), 100, 80, const [_floor], params);

void main() {
  group('otsuThreshold', () {
    test('matches a hand-worked example', () {
      // {0, 0, 1, 3}: t = 2 and 3 tie (bin 2 is empty); eta = 64 / 72.
      final result = otsuThreshold(_histogram({0: 2, 1: 1, 3: 1}));
      expect(result.threshold, 2);
      expect(result.separabilityBp, 8888);
    });

    test('picks the middle of a gap between two spikes', () {
      final result = otsuThreshold(_histogram({10: 500, 200: 100}));
      expect(result.threshold, (11 + 200) ~/ 2);
      expect(result.separabilityBp, 10000);
    });

    test('has no split for a single value or an empty histogram', () {
      expect(otsuThreshold(_histogram({7: 40})).threshold, 0);
      expect(otsuThreshold(Int32List(256)).threshold, 0);
    });
  });

  test('distanceMap takes the nearest, shadow-aware background colour', () {
    const light = BackgroundColor(
      y: 230,
      cb: 128,
      cr: 128,
      r: 230,
      g: 230,
      b: 230,
      segments: 4,
      shadowTolerance: 12,
    );
    final ycc = Uint8List.fromList([
      40,
      128,
      128,
      220,
      128,
      128,
      140,
      128,
      128,
    ]);
    // Darker neutral pixels count dY at half against the light colour.
    expect(distanceMap(ycc, const [_floor, light]), [0, 5, 45]);
  });

  group('flood and holes', () {
    // A ring of high distance around a low-distance centre.
    final distance = Uint8List.fromList([
      for (final row in [
        '.........',
        '.#######.',
        '.#.....#.',
        '.#.....#.',
        '.#.....#.',
        '.#.....#.',
        '.#.....#.',
        '.#######.',
        '.........',
      ])
        for (final c in row.split('')) c == '#' ? 200 : 0,
    ]);

    test('the flood stops at the ring and leaves its centre', () {
      final mask = floodBackground(distance, 9, 9, 64);
      expect(_rows(mask, 9), [
        '.........',
        '.#######.',
        '.#######.',
        '.#######.',
        '.#######.',
        '.#######.',
        '.#######.',
        '.#######.',
        '.........',
      ]);
    });

    test('a big enclosed floor region becomes a hole', () {
      final mask = floodBackground(distance, 9, 9, 64);
      reclaimHoles(mask, distance, 9, 9, 64, 25, 4);
      expect(_rows(mask, 9)[4], '.#.....#.');
    });

    test('a smaller region stays', () {
      final mask = floodBackground(distance, 9, 9, 64);
      reclaimHoles(mask, distance, 9, 9, 64, 26, 4);
      expect(_rows(mask, 9)[4], '.#######.');
    });

    test('floorNoise is twice the flooded median plus the margin', () {
      final mask = floodBackground(distance, 9, 9, 64);
      final noisy = Uint8List.fromList([
        for (var i = 0; i < 81; i++) mask[i] == 0 ? i % 3 : 200,
      ]);
      expect(floorNoise(mask, noisy, 4), 2 * 1 + 4);
    });

    test('a region far from the floor colour stays', () {
      final tinted = Uint8List.fromList([
        for (final d in distance) d == 0 ? 40 : d,
      ]);
      final mask = floodBackground(tinted, 9, 9, 64);
      reclaimHoles(mask, tinted, 9, 9, 64, 1, 4);
      expect(_rows(mask, 9)[4], '.#######.');
    });

    test('a print just past the floor noise stays', () {
      final printed = Uint8List.fromList([
        for (final d in distance) d == 0 ? 5 : d,
      ]);
      final mask = floodBackground(printed, 9, 9, 64);
      reclaimHoles(mask, printed, 9, 9, 64, 1, 4);
      expect(_rows(mask, 9)[4], '.#######.');
      reclaimHoles(mask, printed, 9, 9, 64, 1, 5);
      expect(_rows(mask, 9)[4], '.#.....#.');
    });
  });

  group('morphology', () {
    test('dilate grows a pixel into a square, erode shrinks it back', () {
      final dot = _mask(['.....', '.....', '..#..', '.....', '.....']);
      final grown = dilateMask(dot, 5, 5, 1);
      expect(_rows(grown, 5), ['.....', '.###.', '.###.', '.###.', '.....']);
      expect(_rows(erodeMask(grown, 5, 5, 1), 5), _rows(dot, 5));
    });

    test('windows are clipped at the edges', () {
      final edge = _mask(['###..', '###..', '###..', '###..']);
      expect(_rows(erodeMask(edge, 5, 4, 1), 5), [
        '##...',
        '##...',
        '##...',
        '##...',
      ]);
    });

    test('open drops thin bits, close bridges small gaps', () {
      final mask = _mask([
        '#...........',
        '............',
        '..###.###...',
        '..###.###...',
        '..###.###...',
        '............',
        '...........#',
        '############',
      ]);
      final opened = openMask(mask, 12, 8, 1);
      expect(_rows(opened, 12), [
        '............',
        '............',
        '..###.###...',
        '..###.###...',
        '..###.###...',
        '............',
        '............',
        '............',
      ]);
      expect(
        _rows(closeMask(opened, 12, 8, 1), 12).sublist(2, 5),
        everyElement('..#######...'),
      );
    });
  });

  test('keepLargeComponents keeps both of a pair and drops specks', () {
    final mask = _mask([
      '###.....##',
      '###......#',
      '###.......',
      '..........',
      '......###.',
      '#.....###.',
      '.......##.',
    ]);
    expect(keepLargeComponents(mask, 10, 7, 5000, 2), 2);
    expect(_rows(mask, 10), [
      '###.......',
      '###.......',
      '###.......',
      '..........',
      '......###.',
      '......###.',
      '.......##.',
    ]);
  });

  test('keepLargeComponents joins diagonal neighbours', () {
    final mask = _mask(['#...', '.#..', '..#.', '....']);
    keepLargeComponents(mask, 4, 4, 10000, 3);
    expect(_rows(mask, 4), ['#...', '.#..', '..#.', '....']);
  });

  test('fillSmallHoles fills small enclosed holes only', () {
    final mask = _mask([
      '#########.',
      '#.##...##.',
      '#.##...##.',
      '####...###',
      '##########',
    ]);
    fillSmallHoles(mask, 10, 5, 5);
    expect(_rows(mask, 10), [
      '#########.',
      '####...##.',
      '####...##.',
      '####...###',
      '##########',
    ]);
  });

  group('buildMask', () {
    int? square(int x, int y) =>
        x >= 35 && x < 65 && y >= 25 && y < 55 ? 240 : null;

    test('finds a clear piece', () {
      final result = _build(square);
      expect(result.status, CutoutStatus.ok);
      expect(result.threshold, 64);
      expect(result.coverageBp, 900 * 10000 ~/ 8000);
      expect(result.borderForegroundBp, 0);
      expect(result.mask, _ycc(square).indexed);
    });

    test('a tiny difference is noItem', () {
      final result = _build((x, y) => x < 5 && y < 5 ? 240 : null);
      expect(result.status, CutoutStatus.noItem);
    });

    test('a faint piece is lowContrast', () {
      final result = _build(
        (x, y) => x >= 35 && x < 65 && y >= 25 && y < 55 ? 54 : null,
      );
      expect(result.status, CutoutStatus.lowContrast);
      expect(result.threshold, (1 + 14) ~/ 2);
    });

    test('poor separability is lowContrast', () {
      final result = _build(
        square,
        const CutoutParams(minSeparabilityBp: 10001),
      );
      expect(result.status, CutoutStatus.lowContrast);
    });

    test('scattered specks are cleaned up to noItem', () {
      final result = _build((x, y) => x % 4 == 0 && y % 4 == 0 ? 240 : null);
      expect(result.status, CutoutStatus.noItem);
    });

    test('a piece filling the frame is fillsFrame', () {
      final result = _build(
        (x, y) => x >= 3 && x < 97 && y >= 3 && y < 77 ? 240 : null,
      );
      expect(result.status, CutoutStatus.fillsFrame);
    });

    test('a piece running off three edges is cutOff', () {
      final result = _build((x, y) => x < 60 ? 240 : null);
      expect(result.status, CutoutStatus.cutOff);
      expect(result.borderForegroundBp, greaterThan(4000));
    });

    group('separate parts', () {
      // 10x10 squares well apart from each other and the edges.
      const squares = [(10, 10), (45, 10), (80, 10), (45, 55)];
      int? parts(int count, int x, int y) {
        for (final (left, top) in squares.take(count)) {
          if (x >= left && x < left + 10 && y >= top && y < top + 10) {
            return 240;
          }
        }
        return null;
      }

      test('up to three are ok, like a pair of shoes', () {
        for (final count in [1, 2, 3]) {
          final result = _build((x, y) => parts(count, x, y));
          expect(result.status, CutoutStatus.ok, reason: '$count parts');
          expect(result.components, count);
        }
      });

      test('four are too many pieces for one photo', () {
        final result = _build((x, y) => parts(4, x, y));
        expect(result.status, CutoutStatus.tooManyPieces);
        expect(result.components, 4);
      });
    });

    group('touched sides', () {
      // A square with thin arms out to the left, right and top edges.
      int? arms(int x, int y, {required bool up}) {
        final body = x >= 35 && x < 65 && y >= 25 && y < 55;
        final across = y >= 38 && y < 42;
        final top = up && x >= 48 && x < 52 && y < 25;
        return body || across || top ? 240 : null;
      }

      test('two sides are ok', () {
        final result = _build((x, y) => arms(x, y, up: false));
        expect(result.status, CutoutStatus.ok);
        expect(result.touchedSides, 2);
      });

      test('three sides are cutOff, even with little border', () {
        final result = _build((x, y) => arms(x, y, up: true));
        expect(result.status, CutoutStatus.cutOff);
        expect(result.touchedSides, 3);
        expect(result.borderForegroundBp, lessThan(4000));
      });
    });
  });
}

extension on Uint8List {
  /// 1 where this Y'CbCr image differs from the floor.
  Uint8List get indexed => Uint8List.fromList([
    for (var p = 0; p < length; p += 3) this[p] == 40 ? 0 : 1,
  ]);
}
