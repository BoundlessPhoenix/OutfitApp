import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/imaging/color_distance.dart';

void main() {
  group('Y\'CbCr', () {
    test('greys have neutral chroma', () {
      for (final v in [0, 1, 64, 128, 200, 255]) {
        expect(lumaOf(v, v, v), v, reason: 'luma of $v');
        expect(cbOf(v, v, v), 128, reason: 'cb of $v');
        expect(crOf(v, v, v), 128, reason: 'cr of $v');
      }
    });

    test('primaries match BT.601 full range', () {
      expect(
        [lumaOf(255, 0, 0), cbOf(255, 0, 0), crOf(255, 0, 0)],
        [77, 85, 255],
      );
      expect(
        [lumaOf(0, 255, 0), cbOf(0, 255, 0), crOf(0, 255, 0)],
        [149, 43, 21],
      );
      expect(
        [lumaOf(0, 0, 255), cbOf(0, 0, 255), crOf(0, 0, 255)],
        [29, 255, 107],
      );
    });

    test('chroma is clamped to a byte', () {
      for (var r = 0; r < 256; r += 51) {
        for (var g = 0; g < 256; g += 51) {
          for (var b = 0; b < 256; b += 51) {
            expect(cbOf(r, g, b), inInclusiveRange(0, 255));
            expect(crOf(r, g, b), inInclusiveRange(0, 255));
          }
        }
      }
    });

    test('rgbToYcc converts RGB and skips alpha', () {
      final rgba = Uint8List.fromList([255, 0, 0, 9, 10, 10, 10, 200]);
      expect(rgbToYcc(rgba, channels: 4), [77, 85, 255, 10, 128, 128]);
      expect(rgbToYcc(Uint8List.fromList([0, 0, 255])), [29, 255, 107]);
    });
  });

  group('colorDistance', () {
    test('is zero for the same colour and symmetric', () {
      expect(colorDistance(90, 100, 110, 90, 100, 110), 0);
      expect(
        colorDistance(10, 200, 30, 240, 20, 128),
        colorDistance(240, 20, 128, 10, 200, 30),
      );
    });

    test('counts chroma double', () {
      expect(colorDistance(100, 128, 128, 110, 128, 128), 10);
      expect(colorDistance(100, 128, 128, 100, 138, 128), 14);
      expect(colorDistance(100, 128, 128, 100, 128, 138), 14);
      expect(colorDistance(0, 128, 128, 3, 132, 132), 8);
    });

    test('clamps to 255', () {
      expect(colorDistance(0, 0, 0, 255, 255, 255), 255);
      expect(colorDistance(0, 128, 128, 255, 128, 128), 255);
    });
  });

  group('backgroundDistance', () {
    int plain(List<int> p, List<int> b) =>
        colorDistance(p[0], p[1], p[2], b[0], b[1], b[2]);
    int shadowAware(List<int> p, List<int> b) =>
        backgroundDistance(p[0], p[1], p[2], b[0], b[1], b[2], 12);

    test('halves dY for a dimmed copy of the background', () {
      expect(shadowAware([140, 128, 128], [230, 128, 128]), 45);
      // (200, 100, 150) at half brightness; chroma scales towards 128.
      expect(shadowAware([100, 114, 139], [200, 100, 150]), 55);
      expect(plain([100, 114, 139], [200, 100, 150]), 103);
    });

    test('is plain for brighter pixels and other colours', () {
      expect(shadowAware([220, 128, 128], [40, 128, 128]), 180);
      // Navy on a light sheet: darker, but its chroma isn't the sheet's.
      final navy = [45, 150, 120];
      expect(shadowAware(navy, [233, 128, 128]), plain(navy, [233, 128, 128]));
    });

    test('black and charcoal stay far from a light sheet', () {
      expect(shadowAware([22, 129, 128], [233, 127, 129]), 105);
      expect(shadowAware([70, 129, 128], [233, 127, 129]), 81);
    });
  });

  group('sqrtByte', () {
    test('floors exact roots and their neighbours', () {
      for (var r = 0; r < 255; r++) {
        expect(sqrtByte(r * r), r);
        if (r > 0) expect(sqrtByte(r * r - 1), r - 1);
        expect(sqrtByte(r * r + 2 * r), r);
      }
    });

    test('clamps at 255', () {
      expect(sqrtByte(254 * 254 + 2 * 254), 254);
      expect(sqrtByte(65025), 255);
      expect(sqrtByte(325125), 255);
    });
  });
}
