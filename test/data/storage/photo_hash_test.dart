import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:outfit_app/data/imaging/cutout_pipeline.dart';
import 'package:outfit_app/data/storage/photo_hash.dart';
import 'package:path/path.dart' as p;

import '../imaging/scenes.dart';

// The duplicate key: change only on purpose, since old pieces stop matching re-adds.
const _pinnedNavyOnLight =
    'f3c1eae9892ff6a488ab17df1dde941e8a0534ea47b12e5c099572e950a5ef45';

Uint8List _original(Uint8List input) {
  final result = runCutout(input);
  expect(result.status, CutoutStatus.ok);
  return result.original!;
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

void main() {
  group('photoHash', () {
    test('matches the SHA-256 known answer', () {
      expect(
        photoHash(utf8.encode('abc')),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('the pipeline original of a fixed scene has a pinned hash', () {
      final original = _original(renderScene(navyOnLight()).jpeg());
      expect(photoHash(original), _pinnedNavyOnLight);
    });

    test('copies that differ only in metadata give the same original', () {
      final scene = renderScene(navyOnLight());
      Uint8List encode(void Function(img.ExifData exif) edit) {
        final image = scene.toImage();
        edit(image.exif);
        return img.encodeJpg(image);
      }

      final plain = encode((_) {});
      final inputs = [
        plain,
        encode((exif) {
          exif.imageIfd['Make'] = img.IfdValueAscii('Phone');
          exif.imageIfd['DateTime'] = img.IfdValueAscii('2026:12:18 10:00:00');
        }),
        encode((exif) {
          exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
          exif.gpsIfd['GPSLatitude'] = img.IfdValueRational.list([
            img.Rational(51, 1),
            img.Rational(30, 1),
            img.Rational(0, 1),
          ]);
        }),
        encode((exif) => exif.imageIfd.orientation = 1),
        _withSegment(plain, 0xe1, [
          ...utf8.encode('http://ns.adobe.com/xap/1.0/'),
          0,
          ...utf8.encode('<x:xmpmeta/>'),
        ]),
      ];
      final distinct = {for (final bytes in inputs) photoHash(bytes)};
      expect(distinct, hasLength(inputs.length));

      final originals = [for (final bytes in inputs) _original(bytes)];
      for (final original in originals.skip(1)) {
        expect(original, originals.first);
      }
      final hashes = {for (final original in originals) photoHash(original)};
      expect(hashes, hasLength(1));
    });

    test('the same input gives the same hash and scenes differ', () {
      final navy = renderScene(navyOnLight()).jpeg();
      expect(photoHash(_original(navy)), photoHash(_original(navy)));
      final white = renderScene(whiteOnDark()).jpeg();
      expect(photoHash(_original(white)), isNot(photoHash(_original(navy))));
    });
  });

  group('hashFiles', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('photo_hash_test');
    });

    tearDown(() async {
      await dir.delete(recursive: true);
    });

    test('keeps order and gives null for missing files and folders', () async {
      final a = p.join(dir.path, 'a.jpg');
      final b = p.join(dir.path, 'b.jpg');
      await File(a).writeAsBytes([1, 2, 3]);
      await File(b).writeAsBytes([4, 5, 6]);
      final folder = (await Directory(p.join(dir.path, 'sub')).create()).path;
      final missing = p.join(dir.path, 'missing.jpg');

      final hashes = await hashFiles([b, missing, a, folder, b]);
      expect(hashes, [
        photoHash([4, 5, 6]),
        null,
        photoHash([1, 2, 3]),
        null,
        photoHash([4, 5, 6]),
      ]);
    });

    test('gives an empty list for no paths', () async {
      expect(await hashFiles(const []), isEmpty);
    });
  });
}
