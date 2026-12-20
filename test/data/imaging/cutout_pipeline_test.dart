import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:outfit_app/data/imaging/cutout_pipeline.dart';

import 'scenes.dart';

const _params = CutoutParams();

/// Mask IoU of the cutout's alpha (>= 128) against the scene's truth.
double _iou(Scene scene, CutoutResult result) {
  final display = img.decodePng(result.display!)!;
  final crop = result.metrics.crop!;
  expect((display.width, display.height), (crop.width, crop.height));
  var both = 0;
  var either = 0;
  for (var y = 0; y < scene.height; y++) {
    for (var x = 0; x < scene.width; x++) {
      final truth = scene.truth[y * scene.width + x] == 1;
      final cx = x - crop.left;
      final cy = y - crop.top;
      final cut =
          cx >= 0 &&
          cy >= 0 &&
          cx < crop.width &&
          cy < crop.height &&
          display.getPixel(cx, cy).a >= 128;
      if (truth && cut) both++;
      if (truth || cut) either++;
    }
  }
  return both / either;
}

/// Truth pixels more than 2 px inside the edge whose alpha is below 128.
int _deepMisses(Scene scene, CutoutResult result) {
  final display = img.decodePng(result.display!)!;
  final crop = result.metrics.crop!;
  final w = scene.width;
  final h = scene.height;
  bool inside(int x, int y) {
    for (var dy = -2; dy <= 2; dy++) {
      for (var dx = -2; dx <= 2; dx++) {
        final nx = x + dx;
        final ny = y + dy;
        if (nx < 0 || ny < 0 || nx >= w || ny >= h) return false;
        if (scene.truth[ny * w + nx] == 0) return false;
      }
    }
    return true;
  }

  var missed = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!inside(x, y)) continue;
      final cx = x - crop.left;
      final cy = y - crop.top;
      final out = cx < 0 || cy < 0 || cx >= crop.width || cy >= crop.height;
      if (out || display.getPixel(cx, cy).a < 128) missed++;
    }
  }
  return missed;
}

int _alphaAt(CutoutResult result, int x, int y) {
  final crop = result.metrics.crop!;
  return img
      .decodePng(result.display!)!
      .getPixel(x - crop.left, y - crop.top)
      .a
      .toInt();
}

int _fnv1a(Uint8List bytes) {
  var hash = 0x811c9dc5;
  for (final b in bytes) {
    hash = ((hash ^ b) * 0x01000193) & 0xffffffff;
  }
  return hash;
}

bool _isJpeg(Uint8List bytes) => bytes[0] == 0xff && bytes[1] == 0xd8;

/// Markers of the JPEG's segments up to its first scan.
List<int> _jpegMarkers(Uint8List jpeg) {
  final markers = <int>[];
  var p = 2;
  while (p + 4 <= jpeg.length && jpeg[p] == 0xff) {
    final marker = jpeg[p + 1];
    markers.add(marker);
    if (marker == 0xda) break;
    p += 2 + (jpeg[p + 2] << 8 | jpeg[p + 3]);
  }
  return markers;
}

/// [jpeg] with an extra segment right after its start marker.
Uint8List _withSegment(Uint8List jpeg, int marker, List<int> payload) {
  final length = payload.length + 2;
  return Uint8List.fromList([
    ...jpeg.sublist(0, 2),
    0xff,
    marker,
    length >> 8,
    length & 0xff,
    ...payload,
    ...jpeg.sublist(2),
  ]);
}

/// Mean absolute RGB difference of two same-size images, x100.
int _meanDiff(img.Image a, img.Image b) {
  final x = a.getBytes(order: img.ChannelOrder.rgb);
  final y = b.getBytes(order: img.ChannelOrder.rgb);
  var sum = 0;
  for (var i = 0; i < x.length; i++) {
    sum += (x[i] - y[i]).abs();
  }
  return sum * 100 ~/ x.length;
}

void main() {
  final cache = <SceneSpec Function(), (Scene, CutoutResult)>{};
  (Scene, CutoutResult) cut(SceneSpec Function() spec) =>
      cache.putIfAbsent(spec, () {
        final scene = renderScene(spec());
        return (scene, runCutout(scene.png()));
      });

  group('clean scenes', () {
    for (final (name, spec) in [
      ('white garment on a dark floor', whiteOnDark),
      ('navy garment on a light sheet', navyOnLight),
      ('red garment on a green floor', redOnGreen),
      ('garment against a wall and floor', wallAndFloor),
    ]) {
      test('$name has IoU >= 0.95', () {
        final (scene, result) = cut(spec);
        expect(result.status, CutoutStatus.ok);
        expect(_iou(scene, result), greaterThanOrEqualTo(0.95));
      });
    }
  });

  group('small photos are cut out at their own size', () {
    for (final (width, height) in [(200, 150), (300, 300), (400, 300)]) {
      for (final (name, spec) in [
        ('navy tee on a light sheet', navyTee(width: width, height: height)),
        (
          'white tee on a dark floor',
          whiteOnDark(width: width, height: height),
        ),
      ]) {
        test('$name at ${width}x$height', () {
          final scene = renderScene(spec);
          final result = runCutout(scene.png());
          expect(result.status, CutoutStatus.ok);
          expect(_iou(scene, result), greaterThanOrEqualTo(0.98));
          final crop = result.metrics.crop!;
          expect(crop.width, lessThanOrEqualTo(width));
          expect(crop.height, lessThanOrEqualTo(height));
          final thumbnail = img.decodePng(result.thumbnail!)!;
          expect(
            (thumbnail.width, thumbnail.height),
            (crop.width, crop.height),
          );
          final original = img.decodeJpg(result.original!)!;
          expect((original.width, original.height), (width, height));
        });
      }
    }
  });

  test('gradient, noise and a soft shadow keep IoU >= 0.92', () {
    final (scene, result) = cut(harshLight);
    expect(result.status, CutoutStatus.ok);
    expect(_iou(scene, result), greaterThanOrEqualTo(0.92));
  });

  group('shapes', () {
    test('a pair of shoes keeps both shoes', () {
      final (scene, result) = cut(shoePair);
      expect(result.status, CutoutStatus.ok);
      expect(_alphaAt(result, 360, 380), 255);
      expect(_alphaAt(result, 600, 370), 255);
      expect(_alphaAt(result, 480, 380), 0);
      expect(_iou(scene, result), greaterThanOrEqualTo(0.95));
    });

    test('floor inside a handle loop becomes transparent', () {
      final (scene, result) = cut(bagWithHandle);
      expect(result.status, CutoutStatus.ok);
      expect(_alphaAt(result, 480, 280), 0);
      expect(_alphaAt(result, 480, 200), 255);
      expect(_iou(scene, result), greaterThanOrEqualTo(0.95));
    });

    test('a small dark print on a white dress stays opaque', () {
      final (scene, result) = cut(printedDress);
      expect(result.status, CutoutStatus.ok);
      expect(_alphaAt(result, 480, 420), 255);
      expect(_iou(scene, result), greaterThanOrEqualTo(0.95));
    });

    test('a sock-sized piece is still found', () {
      final (scene, result) = cut(smallPiece);
      expect(result.status, CutoutStatus.ok);
      expect(_iou(scene, result), greaterThanOrEqualTo(0.95));
    });

    test('a piece touching the bottom edge is still ok', () {
      final (scene, result) = cut(touchingBottom);
      expect(result.status, CutoutStatus.ok);
      expect(result.metrics.borderForegroundBp, greaterThan(0));
      expect(_iou(scene, result), greaterThanOrEqualTo(0.95));
    });
  });

  group('prints near the floor colour stay opaque', () {
    for (final (name, spec) in [
      ('black logo on a white tee, dark floor', blackLogoTee),
      ('charcoal logo on a white tee, dark floor', charcoalLogoTee),
      ('white logo on a navy tee, light sheet', whiteLogoTee),
      ('small black logo', smallLogoTee),
    ]) {
      test(name, () {
        final (scene, result) = cut(spec);
        expect(result.status, CutoutStatus.ok);
        expect(_alphaAt(result, 480, 356), 255);
        expect(_iou(scene, result), greaterThanOrEqualTo(0.95));
      });
    }
  });

  group('cast shadows stay floor', () {
    // Shadows may move the clean scene's crop edges by one working pixel.
    for (final (name, spec) in [
      ("the photographer's 30% shadow on the bottom edge", photographerShadow),
      ('a hard 40% lamp shadow touching the piece', lampShadow),
    ]) {
      test(name, () {
        final (scene, result) = cut(spec);
        expect(result.status, CutoutStatus.ok);
        final crop = result.metrics.crop!;
        final clean = cut(navyOnLight).$2.metrics.crop!;
        expect((crop.left - clean.left).abs(), lessThanOrEqualTo(2));
        expect((crop.top - clean.top).abs(), lessThanOrEqualTo(2));
        expect((crop.width - clean.width).abs(), lessThanOrEqualTo(2));
        expect((crop.height - clean.height).abs(), lessThanOrEqualTo(2));
        expect(_iou(scene, result), greaterThanOrEqualTo(0.95));
      });
    }

    // Muted dark pieces look like shadow but must keep a clean edge.
    for (final (name, spec) in [
      ('dark brown on cream', darkBrownOnCream),
      ('olive on beige', oliveOnBeige),
      ('olive beside a lamp shadow', oliveBesideShadow),
    ]) {
      test('$name keeps a solid edge', () {
        final (scene, result) = cut(spec);
        expect(result.status, CutoutStatus.ok);
        expect(_iou(scene, result), greaterThanOrEqualTo(0.99));
        expect(_deepMisses(scene, result), 0);
      });
    }

    // Neutral dark pieces look like deep shadows but must stay garment.
    for (final (name, spec) in [
      ('a black tee beside a shadow', blackOnLight),
      ('a charcoal tee beside a shadow', charcoalOnLight),
    ]) {
      test(name, () {
        final (scene, result) = cut(spec);
        expect(result.status, CutoutStatus.ok);
        expect(_iou(scene, result), greaterThanOrEqualTo(0.95));
      });
    }
  });

  group('failures', () {
    for (final (name, spec, status) in [
      ('grey on near-grey', greyOnGrey, CutoutStatus.lowContrast),
      ('an empty floor', emptyFloor, CutoutStatus.noItem),
      ('a noisy empty sheet', noisyEmptySheet, CutoutStatus.noItem),
      ('a piece filling the frame', fillsFrame, CutoutStatus.fillsFrame),
      ('random blocks', clutteredFloor, CutoutStatus.clutteredBackground),
      ('a pile of plaid shirts', plaidPile, CutoutStatus.clutteredBackground),
    ]) {
      test('$name gives ${status.name} with only a preview', () {
        final (scene, result) = cut(spec);
        expect(result.status, status);
        expect(result.display, isNull);
        expect(result.thumbnail, isNull);
        final preview = img.decodeJpg(result.original!)!;
        expect((preview.width, preview.height), (scene.width, scene.height));
      });
    }

    final lcg = Lcg(99);
    for (final (name, bytes) in [
      (
        'junk',
        Uint8List.fromList([for (var i = 0; i < 4096; i++) lcg.below(256)]),
      ),
      ('text', Uint8List.fromList(utf8.encode('not a photo at all'))),
      ('nothing', Uint8List(0)),
      (
        'a HEIC header',
        Uint8List.fromList([
          0,
          0,
          0,
          24,
          ...utf8.encode('ftypheic'),
          ...List.filled(64, 0),
        ]),
      ),
      (
        'a cut-off PNG',
        () {
          final png = renderScene(whiteOnDark()).png();
          return Uint8List.sublistView(png, 0, png.length ~/ 3);
        }(),
      ),
    ]) {
      test('$name is unreadable', () {
        final result = runCutout(bytes);
        expect(result.status, CutoutStatus.unreadable);
        expect(result.original, isNull);
      });
    }

    test('only a photo below the technical floor is tooSmall', () {
      expect(_params.minSide, 9);
      for (final (width, height) in [(8, 8), (400, 8), (8, 400)]) {
        final scene = renderScene(
          SceneSpec(
            width: width,
            height: height,
            floor: const SolidFloor(darkFloor),
            pieces: [Piece(Box(2, 2, width - 2, height - 2), white)],
          ),
        );
        final result = runCutout(scene.png());
        expect(
          result.status,
          CutoutStatus.tooSmall,
          reason: '${width}x$height',
        );
        expect(_isJpeg(result.original!), isTrue);
      }
    });

    test('a 9x9 photo at the floor still cuts out', () {
      final scene = renderScene(
        const SceneSpec(
          width: 9,
          height: 9,
          floor: SolidFloor(darkFloor),
          supersample: 4,
          soften: false,
          pieces: [Piece(Box(3, 3, 6, 6), white)],
        ),
      );
      final result = runCutout(scene.png());
      expect(result.status, CutoutStatus.ok);
      expect(_iou(scene, result), 1);
    });

    test('a small plaid pile is still refused, not as tooSmall', () {
      final big = renderScene(plaidPile()).toImage();
      final small = img.copyResize(
        big,
        width: 225,
        height: 169,
        interpolation: img.Interpolation.average,
      );
      final result = runCutout(img.encodePng(small));
      expect(result.status, CutoutStatus.clutteredBackground);
    });

    test('each later check alone still catches the plaid pile', () {
      final source = decodeSource(renderScene(plaidPile()).png(), _params)!;
      for (final (name, params, status) in [
        ('all checks', _params, CutoutStatus.clutteredBackground),
        (
          'any border',
          const CutoutParams(minPlainBp: 0, maxEdgeBp: 10000),
          CutoutStatus.tooManyPieces,
        ),
        (
          'any border and parts',
          const CutoutParams(
            minPlainBp: 0,
            maxEdgeBp: 10000,
            maxComponents: 99,
          ),
          CutoutStatus.cutOff,
        ),
        (
          'only the checks it passed before',
          const CutoutParams(
            minPlainBp: 0,
            maxEdgeBp: 10000,
            maxComponents: 99,
            maxTouchedSides: 4,
          ),
          CutoutStatus.ok,
        ),
      ]) {
        expect(cutCoarse(source, params).status, status, reason: name);
      }
    });
  });

  test('a JPEG with EXIF orientation 6 comes out upright', () {
    final scene = renderScene(navyOnLight());
    final stored = img.copyRotate(scene.toImage(), angle: -90);
    stored.exif.imageIfd.orientation = 6;
    final jpeg = img.encodeJpg(stored, quality: 95);
    expect(img.decodeJpgExif(jpeg)!.imageIfd.orientation, 6);
    expect((stored.width, stored.height), (720, 960));

    final result = runCutout(jpeg);
    expect(result.status, CutoutStatus.ok);
    expect(
      (result.metrics.sourceWidth, result.metrics.sourceHeight),
      (960, 720),
    );
    expect(_iou(scene, result), greaterThanOrEqualTo(0.95));
    final original = img.decodeJpg(result.original!)!;
    expect((original.width, original.height), (960, 720));
  });

  test('a PNG that is already cut out keeps its own alpha', () {
    final scene = renderScene(precutPiece());
    final result = runCutout(scene.png());
    expect(result.status, CutoutStatus.ok);
    expect(result.metrics.precut, isTrue);
    final crop = result.metrics.crop!;
    final display = img.decodePng(result.display!)!;
    for (var y = 0; y < crop.height; y++) {
      for (var x = 0; x < crop.width; x++) {
        final p = ((crop.top + y) * scene.width + crop.left + x) * 4;
        final pixel = display.getPixel(x, y);
        expect(pixel.a.toInt(), scene.pixels[p + 3]);
        if (pixel.a == 0) expect([pixel.r, pixel.g, pixel.b], [0, 0, 0]);
      }
    }
  });

  group('output', () {
    test('a large photo gives capped display, thumbnail and original', () {
      final scene = renderScene(
        whiteOnDark(width: 2400, height: 1800, share: 80),
      );
      final result = runCutout(scene.png());
      expect(result.status, CutoutStatus.ok);
      final display = img.decodePng(result.display!)!;
      expect(display.numChannels, 4);
      expect((display.width, display.height), (1200, 1048));
      final thumbnail = img.decodePng(result.thumbnail!)!;
      expect(thumbnail.numChannels, 4);
      expect((thumbnail.width, thumbnail.height), (400, 349));
      expect(_isJpeg(result.original!), isTrue);
      final original = img.decodeJpg(result.original!)!;
      expect((original.width, original.height), (2048, 1536));
    });

    test('the display is cropped to the piece plus margin', () {
      final (scene, result) = cut(whiteOnDark);
      var left = scene.width;
      var top = scene.height;
      var right = 0;
      var bottom = 0;
      for (var y = 0; y < scene.height; y++) {
        for (var x = 0; x < scene.width; x++) {
          if (scene.truth[y * scene.width + x] == 0) continue;
          if (x < left) left = x;
          if (x >= right) right = x + 1;
          if (y < top) top = y;
          if (y >= bottom) bottom = y + 1;
        }
      }
      const margin = 960 * 300 ~/ 10000;
      final crop = result.metrics.crop!;
      expect(crop.left, inInclusiveRange(left - margin - 4, left - margin));
      expect(crop.top, inInclusiveRange(top - margin - 4, top - margin));
      expect(
        crop.left + crop.width,
        inInclusiveRange(right + margin, right + margin + 4),
      );
      expect(
        crop.top + crop.height,
        inInclusiveRange(bottom + margin, bottom + margin + 4),
      );

      final display = img.decodePng(result.display!)!;
      final w = display.width - 1;
      final h = display.height - 1;
      for (final (x, y) in [(0, 0), (w, 0), (0, h), (w, h)]) {
        expect(display.getPixel(x, y).a, 0);
      }
      final thumbnail = img.decodePng(result.thumbnail!)!;
      expect((thumbnail.width, thumbnail.height), (400, 351));
    });

    test('the original drops Exif, GPS, XMP and IPTC; it and the cutout keep the ICC', () {
      final icc = Uint8List.fromList([for (var i = 0; i < 200; i++) i]);
      final photo = renderScene(whiteOnDark()).toImage()
        ..iccProfile = img.IccProfile(
          'ICC_PROFILE',
          img.IccProfileCompression.none,
          icc,
        );
      photo.exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
      photo.exif.gpsIfd['GPSLatitude'] = img.IfdValueRational.list([
        img.Rational(51, 1),
        img.Rational(30, 1),
        img.Rational(0, 1),
      ]);
      var jpeg = img.encodeJpg(photo);
      jpeg = _withSegment(jpeg, 0xe1, [
        ...utf8.encode('http://ns.adobe.com/xap/1.0/'),
        0,
        ...utf8.encode('<x:xmpmeta/>'),
      ]);
      jpeg = _withSegment(jpeg, 0xed, [...utf8.encode('Photoshop 3.0'), 0]);
      expect(img.decodeJpgExif(jpeg)!.gpsIfd.isEmpty, isFalse);
      expect(_jpegMarkers(jpeg), containsAll(<int>[0xe1, 0xed]));

      final result = runCutout(jpeg);
      expect(result.status, CutoutStatus.ok);
      final markers = _jpegMarkers(result.original!);
      expect(markers, isNot(contains(0xe1)));
      expect(markers, isNot(contains(0xed)));
      expect(img.decodeJpgExif(result.original!)?.gpsIfd.isEmpty ?? true, true);
      expect(img.decodeJpg(result.original!)!.iccProfile!.data, icc);
      // The analyzer reads Display P3 from here.
      expect(img.decodePng(result.display!)!.iccProfile!.decompressed(), icc);
    });

    test('a failed run also gives a clean original', () {
      final photo = renderScene(emptyFloor()).toImage();
      photo.exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
      final result = runCutout(img.encodeJpg(photo));
      expect(result.status, CutoutStatus.noItem);
      expect(_jpegMarkers(result.original!), isNot(contains(0xe1)));
    });

    test('a PNG photo gets a JPEG original', () {
      final (_, result) = cut(navyOnLight);
      expect(_isJpeg(result.original!), isTrue);
    });
  });

  group('determinism', () {
    test('two runs give identical bytes', () {
      for (final spec in [whiteOnDark, harshLight, precutPiece]) {
        final input = renderScene(spec()).png();
        final a = runCutout(input);
        final b = runCutout(input);
        expect(a.display, b.display);
        expect(a.thumbnail, b.thumbnail);
        expect(a.original, b.original);
      }
    });

    test('core mask hashes are pinned', () {
      final hashes = {
        for (final (name, spec) in [
          ('whiteOnDark', whiteOnDark),
          ('harshLight', harshLight),
          ('bagWithHandle', bagWithHandle),
        ])
          name: _fnv1a(
            cutCoarse(
              decodeSource(renderScene(spec()).png(), _params)!,
              _params,
            ).mask,
          ),
      };
      expect(hashes, {
        'whiteOnDark': 2861780706,
        'harshLight': 2004560928,
        'bagWithHandle': 3005762453,
      });
    });
  });

  group('decodeSource', () {
    test('converts grey, grey-alpha and 16-bit PNGs to 8-bit RGB(A)', () {
      for (final (channels, format, expected) in [
        (1, img.Format.uint8, 3),
        (2, img.Format.uint8, 4),
        (3, img.Format.uint16, 3),
      ]) {
        final png = img.encodePng(
          img.Image(
            width: 300,
            height: 200,
            numChannels: channels,
            format: format,
          ),
        );
        final source = decodeSource(png, _params)!;
        expect(source.numChannels, expected);
        expect(source.format, img.Format.uint8);
        expect(source.hasPalette, isFalse);
      }
    });

    test('keeps 16-bit colour values', () {
      for (final channels in [3, 4]) {
        final deep = img.Image(
          width: 300,
          height: 200,
          numChannels: channels,
          format: img.Format.uint16,
        );
        for (final p in deep) {
          p
            ..r = 65535
            ..g = 32768
            ..b = 1000;
          if (channels == 4) p.a = 65535;
        }
        final source = decodeSource(img.encodePng(deep), _params)!;
        expect(source.numChannels, channels);
        final p = source.getPixel(150, 100);
        expect([p.r, p.g, p.b], [255, 128, 3]);
        if (channels == 4) expect(p.a, 255);
      }
    });

    test('expands a palette PNG to RGB', () {
      final indexed = img.Image(
        width: 300,
        height: 200,
        numChannels: 3,
        withPalette: true,
      );
      indexed.palette!
        ..setRgb(0, 10, 200, 30)
        ..setRgb(1, 250, 5, 5);
      for (final p in indexed) {
        p.index = p.x >= 150 ? 1 : 0;
      }
      final source = decodeSource(img.encodePng(indexed), _params)!;
      expect(source.hasPalette, isFalse);
      expect(source.numChannels, 3);
      final left = source.getPixel(10, 10);
      final right = source.getPixel(290, 10);
      expect([left.r, left.g, left.b], [10, 200, 30]);
      expect([right.r, right.g, right.b], [250, 5, 5]);
    });

    test('a big JPEG is capped to the source long edge', () {
      const small = CutoutParams(sourceLongEdge: 512);
      final jpeg = renderScene(whiteOnDark(width: 1200, height: 900)).jpeg();
      final source = decodeSource(jpeg, small)!;
      expect((source.width, source.height), (512, 384));
    });

    test('every EXIF orientation comes out upright when capped', () {
      const small = CutoutParams(sourceLongEdge: 512);
      // The red patch sits in one corner, so each wrong turn moves it.
      final upright = renderScene(
        SceneSpec(
          width: 960,
          height: 720,
          floor: const SolidFloor(lightSheet),
          pieces: [
            Piece(trousers(470, 120, 640, 300), navy),
            const Piece(Box(80, 60, 300, 150), red),
          ],
        ),
      ).toImage();
      final reference = decodeSource(img.encodeJpg(upright), small)!;
      img.Image copy() => img.Image.from(upright);
      final stored = {
        1: copy(),
        2: img.flipHorizontal(copy()),
        3: img.copyRotate(upright, angle: 180),
        4: img.flipVertical(copy()),
        5: img.copyRotate(img.flipHorizontal(copy()), angle: -90),
        6: img.copyRotate(upright, angle: -90),
        7: img.copyRotate(img.flipHorizontal(copy()), angle: 90),
        8: img.copyRotate(upright, angle: 90),
      };
      for (final MapEntry(key: orientation, value: image) in stored.entries) {
        image.exif.imageIfd.orientation = orientation;
        final source = decodeSource(img.encodeJpg(image), small)!;
        final reason = 'orientation $orientation';
        expect((source.width, source.height), (512, 384), reason: reason);
        final patch = source.getPixel(101, 56);
        expect(patch.r, greaterThan(150), reason: reason);
        expect(patch.g, lessThan(80), reason: reason);
        // JPEG's asymmetric quantisation alone differs a little when turned.
        expect(_meanDiff(source, reference), lessThan(150), reason: reason);
      }
    });

    test('a capped cut-out PNG keeps its edge colour', () {
      const small = CutoutParams(sourceLongEdge: 512);
      final source = decodeSource(renderScene(precutPiece()).png(), small)!;
      expect((source.width, source.height), (512, 384));
      var edges = 0;
      for (final p in source) {
        if (p.a < 64 || p.a == 255) continue;
        edges++;
        expect((p.r - red.r).abs(), lessThanOrEqualTo(6));
        expect((p.g - red.g).abs(), lessThanOrEqualTo(6));
        expect((p.b - red.b).abs(), lessThanOrEqualTo(6));
      }
      expect(edges, greaterThan(100));
    });

    test('refuses photos above maxSourcePixels before decoding', () {
      final scene = renderScene(whiteOnDark());
      for (final bytes in [scene.png(), scene.jpeg()]) {
        const limit = CutoutParams(maxSourcePixels: 960 * 720);
        const tight = CutoutParams(maxSourcePixels: 960 * 720 - 1);
        expect(decodeSource(bytes, limit), isNotNull);
        expect(decodeSource(bytes, tight), isNull);
        expect(runCutout(bytes, params: tight).status, CutoutStatus.unreadable);
      }
      expect(const CutoutParams().maxSourcePixels, 50000000);
    });
  });

  test('boxBlur3 averages a 3x3 window with replicated edges', () {
    final rgb = Uint8List(27)..fillRange(0, 3, 90);
    final blurred = boxBlur3(rgb, 3, 3);
    expect(
      [for (var i = 0; i < 27; i += 3) blurred[i]],
      [40, 20, 0, 20, 10, 0, 0, 0, 0],
    );
  });
}
