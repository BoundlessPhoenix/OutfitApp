import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:outfit_app/data/imaging/oklab.dart';
import 'package:outfit_app/data/imaging/piece_analyzer.dart';
import 'package:outfit_app/data/imaging/srgb_table.dart';
import 'package:outfit_engine/outfit_engine.dart';

import 'analysis_pins.dart';
import 'scenes.dart';

double _linear(int byte) {
  final v = byte / 255;
  return v <= 0.04045
      ? v / 12.92
      : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
}

int _byte(double linear) {
  final v = linear <= 0.0031308
      ? linear * 12.92
      : 1.055 * math.pow(linear, 1 / 2.4) - 0.055;
  return (v * 255).round().clamp(0, 255);
}

List<double> _times(List<List<double>> m, List<double> v) => [
  for (final row in m) row[0] * v[0] + row[1] * v[1] + row[2] * v[2],
];

// OKLab's matrices, as published.
const _m1 = [
  [0.4122214708, 0.5363325363, 0.0514459929],
  [0.2119034982, 0.6806995451, 0.1073969566],
  [0.0883024619, 0.2817188376, 0.6299787005],
];
const _m2 = [
  [0.2104542553, 0.7936177850, -0.0040720468],
  [1.9779984951, -2.4285922050, 0.4505937099],
  [0.0259040371, 0.7827717662, -0.8086757660],
];

// Linear Display P3 to linear sRGB and back (both D65).
const _p3ToSrgb = [
  [1.2249401, -0.2249404, 0.0],
  [-0.0420569, 1.0420571, 0.0],
  [-0.0196376, -0.0786361, 1.0982735],
];
const _srgbToP3 = [
  [0.8224621, 0.1775380, 0.0],
  [0.0331941, 0.9668058, 0.0],
  [0.0170827, 0.0723974, 0.9105199],
];

/// [image] after a PNG round trip with [profile] as its ICC profile, as display.png stores it.
img.Image _withProfile(img.Image image, List<int>? profile) => img.decodePng(
  img.encodePng(
    img.Image.from(image)
      ..iccProfile = profile == null
          ? null
          : img.IccProfile(
              'ICC Profile',
              img.IccProfileCompression.none,
              Uint8List.fromList(profile),
            ),
  ),
)!;

void main() {
  group('pinned analyses', () {
    for (final MapEntry(key: name, value: (scene, pinned))
        in analysisPins.entries) {
      test(name, () => expect(analyzeCutout(sceneCutout(scene)), pinned));
    }
  });

  group('OKLab', () {
    test('the sRGB table is the sRGB curve, rounded', () {
      expect(srgbToLinear, [
        for (var c = 0; c < 256; c++) (_linear(c) * 65536).round(),
      ]);
    });

    test('matches floating point within 0.0006 in L, 0.002 in a and b', () {
      final out = Int32List(3);
      var maxL = 0.0;
      var maxAb = 0.0;
      for (var r = 0; r < 256; r += 5) {
        for (var g = 0; g < 256; g += 5) {
          for (var b = 0; b < 256; b += 5) {
            okLab(r, g, b, srgbToLms, out, 0);
            final lms = _times(_m1, [_linear(r), _linear(g), _linear(b)]);
            final lab = _times(_m2, [
              for (final v in lms) math.pow(v, 1 / 3).toDouble(),
            ]);
            maxL = math.max(maxL, (out[0] / 4096 - lab[0]).abs());
            maxAb = math.max(maxAb, (out[1] / 4096 - lab[1]).abs());
            maxAb = math.max(maxAb, (out[2] / 4096 - lab[2]).abs());
          }
        }
      }
      expect(maxL, lessThanOrEqualTo(0.0006));
      expect(maxAb, lessThanOrEqualTo(0.002));
    });

    test('LMS stays in the cube-root table, and P3 is M1 times P3 to sRGB', () {
      for (final row in [...srgbToLms, ...p3ToLms]) {
        expect(row, everyElement(greaterThanOrEqualTo(0)));
        expect(row[0] + row[1] + row[2], 4096);
      }
      for (var i = 0; i < 3; i++) {
        for (var j = 0; j < 3; j++) {
          final product = [
            for (var k = 0; k < 3; k++) _m1[i][k] * _p3ToSrgb[k][j],
          ].reduce((x, y) => x + y);
          expect(p3ToLms[i][j], closeTo(product * 4096, 1));
        }
      }
    });
  });

  test('converts Display P3 pixels before measuring', () {
    final original = sceneCutout(redOnGreen);
    final asP3 = img.Image.from(original);
    for (final p in asP3) {
      if (p.a == 0) continue;
      final [r, g, b] = _times(_srgbToP3, [
        _linear(p.r.toInt()),
        _linear(p.g.toInt()),
        _linear(p.b.toInt()),
      ]);
      p
        ..r = _byte(r)
        ..g = _byte(g)
        ..b = _byte(b);
    }
    final reference = analyzeCutout(original).colors.first;
    // The main color's biggest OKLab step from the sRGB original, x4096.
    (bool, int) measure(List<int>? profile) {
      final analysis = analyzeCutout(_withProfile(asP3, profile));
      final c = analysis.colors.first;
      final step = [
        c.l - reference.l,
        c.a - reference.a,
        c.b - reference.b,
      ].map((d) => d.abs()).reduce(math.max);
      return (analysis.p3, step);
    }

    final name = 'Display P3'.codeUnits;
    for (final profile in [
      name,
      [
        for (final c in name) ...[0, c],
      ],
    ]) {
      final (p3, step) = measure(profile);
      expect(p3, isTrue);
      expect(step, lessThanOrEqualTo(8));
    }
    for (final profile in [null, latin1.encode('sRGB IEC61966-2.1')]) {
      final (p3, step) = measure(profile);
      expect(p3, isFalse);
      expect(step, greaterThan(80), reason: 'P3 read as sRGB is a shade off');
    }
  });

  test('a cutout with no fully opaque pixel has a shape but no colors', () {
    final cutout = img.Image(width: 40, height: 80, numChannels: 4)
      ..clear(img.ColorRgba8(200, 30, 40, 200));
    expect(
      analyzeCutout(cutout),
      PieceAnalysis(
        colors: const [],
        edge: 0,
        strong: 0,
        fragmentation: 0,
        aspect: 200,
        twoRun: 0,
        legs: 0,
        p3: false,
      ),
    );
  });
}
