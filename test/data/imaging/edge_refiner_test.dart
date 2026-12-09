import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:outfit_app/data/imaging/background_model.dart';
import 'package:outfit_app/data/imaging/cutout_params.dart';
import 'package:outfit_app/data/imaging/edge_refiner.dart';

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

void main() {
  test('fitLongEdge keeps the aspect ratio and never upscales', () {
    expect(fitLongEdge(4032, 3024, 2048), (2048, 1536));
    expect(fitLongEdge(3024, 4032, 2048), (1536, 2048));
    expect(fitLongEdge(1001, 333, 500), (500, 166));
    expect(fitLongEdge(5000, 1, 500), (500, 1));
    expect(fitLongEdge(300, 200, 400), (300, 200));
  });

  group('cropAroundMask', () {
    Uint8List box(int x0, int y0, int x1, int y1) => Uint8List.fromList([
      for (var y = 0; y < 10; y++)
        for (var x = 0; x < 10; x++)
          x >= x0 && x <= x1 && y >= y0 && y <= y1 ? 1 : 0,
    ]);

    test('maps the mask box to source pixels and adds the margin', () {
      final crop = cropAroundMask(
        box(2, 3, 4, 6),
        10,
        10,
        100,
        100,
        const CutoutParams(),
      );
      expect(crop, const CropRect(16, 26, 38, 48));
    });

    test('scales the margin with the long edge and clamps it', () {
      final crop = cropAroundMask(
        box(0, 3, 9, 6),
        10,
        10,
        1000,
        500,
        const CutoutParams(),
      );
      expect(crop, const CropRect(0, 120, 1000, 260));
    });

    test('is null for an empty mask', () {
      expect(
        cropAroundMask(Uint8List(100), 10, 10, 100, 100, const CutoutParams()),
        isNull,
      );
    });
  });

  group('refineAlpha', () {
    // A 64x64 crop: white left of x = 32, a 50% blend at 32, floor after.
    Uint8List photo({int? darkPrintAt, int? noiseAt}) {
      final rgb = Uint8List(64 * 64 * 3);
      for (var y = 0; y < 64; y++) {
        for (var x = 0; x < 64; x++) {
          var v = x < 32 ? 240 : (x == 32 ? 140 : 40);
          if (x == darkPrintAt) v = 40;
          if (x == noiseAt) v = 50;
          rgb.fillRange((y * 64 + x) * 3, (y * 64 + x) * 3 + 3, v);
        }
      }
      return rgb;
    }

    Uint8List refine(Uint8List rgb) => refineAlpha(
      rgb: rgb,
      width: 64,
      height: 64,
      mask: Uint8List.fromList([
        for (var y = 0; y < 16; y++)
          for (var x = 0; x < 16; x++) x < 8 ? 1 : 0,
      ]),
      maskWidth: 16,
      maskHeight: 16,
      crop: const CropRect(0, 0, 64, 64),
      sourceWidth: 64,
      sourceHeight: 64,
      background: const [_floor],
      threshold: 64,
      params: const CutoutParams(),
    );

    test('is solid inside, clear outside and partial on the blend', () {
      final alpha = refine(photo());
      for (final y in [0, 31, 63]) {
        expect(alpha[y * 64], 255);
        expect(alpha[y * 64 + 31], 255);
        expect(alpha[y * 64 + 32], inInclusiveRange(100, 140));
        expect(alpha[y * 64 + 33], 0);
        expect(alpha[y * 64 + 63], 0);
      }
    });

    test('floor noise near the edge stays clear', () {
      final alpha = refine(photo(noiseAt: 36));
      expect(alpha[10 * 64 + 36], 0);
    });

    test('a dark print away from the edge stays solid', () {
      final alpha = refine(photo(darkPrintAt: 5));
      expect(alpha[10 * 64 + 5], 255);
    });
  });

  group('unmixToRgba', () {
    test('removes the floor from a half-covered pixel', () {
      final rgba = unmixToRgba(
        Uint8List.fromList([140, 140, 140]),
        Uint8List.fromList([128]),
        const [_floor],
      );
      expect(rgba, [239, 239, 239, 128]);
    });

    test('keeps solid pixels and blanks clear ones', () {
      final rgba = unmixToRgba(
        Uint8List.fromList([10, 20, 30, 50, 60, 70]),
        Uint8List.fromList([255, 0]),
        const [_floor],
      );
      expect(rgba, [10, 20, 30, 255, 0, 0, 0, 0]);
    });
  });

  test('premultiply round-trips within rounding', () {
    for (final a in [1, 64, 128, 255]) {
      for (var c = 0; c < 256; c += 15) {
        final back = unpremultiply(
          premultiply(Uint8List.fromList([c, c, c, a])),
        );
        expect(back[3], a);
        expect((back[0] - c).abs(), lessThanOrEqualTo(255 ~/ a ~/ 2 + 1));
      }
    }
    expect(unpremultiply(Uint8List.fromList([9, 9, 9, 0])), [0, 0, 0, 0]);
  });

  test('resizeRgba averages without a dark fringe', () {
    final image = img.Image.fromBytes(
      width: 2,
      height: 1,
      bytes: Uint8List.fromList([255, 255, 255, 255, 0, 0, 0, 0]).buffer,
      numChannels: 4,
    );
    final resized = resizeRgba(image, 1, 1);
    expect(resized.toUint8List(), [255, 255, 255, 127]);
  });
}
