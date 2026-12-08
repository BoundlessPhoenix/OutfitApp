import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/imaging/background_model.dart';
import 'package:outfit_app/data/imaging/color_distance.dart';
import 'package:outfit_app/data/imaging/cutout_params.dart';

const _w = 64;
const _h = 48;
const _params = CutoutParams();

typedef _Color = (int, int, int);

const _light = (230, 228, 224);
const _dark = (40, 38, 36);
const _red = (200, 30, 40);
const _green = (40, 160, 60);
const _blue = (40, 60, 200);

(Uint8List, Uint8List) _image(_Color Function(int x, int y) color) {
  final rgb = Uint8List(_w * _h * 3);
  for (var y = 0; y < _h; y++) {
    for (var x = 0; x < _w; x++) {
      final (r, g, b) = color(x, y);
      final p = (y * _w + x) * 3;
      rgb[p] = r;
      rgb[p + 1] = g;
      rgb[p + 2] = b;
    }
  }
  return (rgb, rgbToYcc(rgb));
}

BackgroundModel _model(_Color Function(int x, int y) color) {
  final (rgb, ycc) = _image(color);
  return buildBackgroundModel(rgb, ycc, _w, _h, _params);
}

_Color _quadrant(int x, int y) {
  final right = x >= _w ~/ 2;
  final bottom = y >= _h ~/ 2;
  if (!bottom) return right ? _red : _light;
  return right ? _green : _blue;
}

void main() {
  test('lowerMedian picks the lower middle value', () {
    final histogram = Int32List(512);
    histogram[256 + 3] = 2;
    histogram[256 + 5] = 1;
    histogram[256 + 9] = 1;
    expect(lowerMedian(histogram, 256, 4), 3);
    histogram[256 + 9] = 2;
    expect(lowerMedian(histogram, 256, 5), 5);
    expect(lowerMedian(histogram, 0, 0), 0);
  });

  test('segments run clockwise from the top-left corner', () {
    final (rgb, ycc) = _image(_quadrant);
    final segments = borderSegmentMedians(rgb, ycc, _w, _h, _params);
    final colors = [for (final s in segments) (s[3], s[4], s[5])];
    expect(colors, [
      ...[_light, _light, _red, _red],
      ...[_red, _red, _green, _green],
      ...[_green, _green, _blue, _blue],
      ...[_blue, _blue, _light, _light],
    ]);
  });

  test('a plain floor gives one colour from all 16 segments', () {
    final model = _model((x, y) => _dark);
    expect(model.segmentCount, 16);
    expect(model.backgroundSegments, 16);
    expect(model.colors, hasLength(1));
    final c = model.colors.single;
    expect([c.r, c.g, c.b], [40, 38, 36]);
    expect(
      [c.y, c.cb, c.cr],
      [lumaOf(40, 38, 36), cbOf(40, 38, 36), crOf(40, 38, 36)],
    );
    expect(c.segments, 16);
  });

  test('a wall above a floor gives two colours, largest first', () {
    final model = _model((x, y) => y < _h * 30 ~/ 100 ? _light : _dark);
    expect(model.colors, hasLength(2));
    expect(model.backgroundSegments, 16);
    expect(model.colors.first.r, _dark.$1);
    expect(model.colors.last.r, _light.$1);
    expect(
      model.colors.first.segments,
      greaterThan(model.colors.last.segments),
    );
  });

  test('a piece covering one border segment is not background', () {
    final model = _model((x, y) => x < 3 && y > 30 ? _red : _dark);
    expect(model.colors, hasLength(1));
    expect(model.colors.single.r, _dark.$1);
    expect(model.backgroundSegments, 15);
  });

  test('equal clusters keep the one that starts earlier first', () {
    final model = _model((x, y) => x < _w ~/ 2 ? _light : _dark);
    expect([for (final c in model.colors) c.segments], [8, 8]);
    expect(model.colors.first.r, _light.$1);
  });

  test('at most three colours are kept', () {
    final model = _model(_quadrant);
    expect(model.colors, hasLength(3));
    expect(
      [for (final c in model.colors) c.r],
      [_light.$1, _red.$1, _green.$1],
    );
    expect(model.backgroundSegments, 12);
  });

  test('a different colour in every segment leaves no background', () {
    final palette = [
      for (var i = 0; i < 16; i++) ((i * 97) % 256, (i * 53) % 256, i * 16),
    ];
    final model = _model((x, y) {
      // Segment index by side, as borderSegmentMedians numbers them.
      final segment = y < 3
          ? x * 4 ~/ _w
          : x >= _w - 3
          ? 4 + y * 4 ~/ _h
          : y >= _h - 3
          ? 11 - x * 4 ~/ _w
          : 15 - y * 4 ~/ _h;
      return palette[segment];
    });
    expect(model.colors, isEmpty);
    expect(model.backgroundSegments, 0);
  });
}
