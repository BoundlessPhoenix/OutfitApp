import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/imaging/cutout_status.dart';
import 'package:outfit_app/data/imaging/piece_analyzer.dart';
import 'package:outfit_app/data/storage/app_storage.dart';
import 'package:outfit_app/data/storage/cutout_runner.dart';
import 'package:outfit_app/data/storage/photo_hash.dart';
import 'package:outfit_app/data/wardrobe_repository.dart';
import 'package:outfit_engine/outfit_engine.dart';
import 'package:path/path.dart' as p;

import '../imaging/scenes.dart';

void main() {
  late Directory root;
  late Directory photos;
  late AppStorage storage;
  late CutoutRunner runner;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cutout_runner_test');
    photos = await Directory.systemTemp.createTemp('cutout_runner_photos');
    storage = AppStorage(root.path);
    runner = CutoutRunner(storage);
  });

  tearDown(() async {
    await root.delete(recursive: true);
    await photos.delete(recursive: true);
  });

  Future<File> photo(String name, Uint8List bytes) async {
    final file = File(p.join(photos.path, name));
    await file.writeAsBytes(bytes, flush: true);
    // An old mtime so a touch during the run would show.
    await file.setLastModified(DateTime(2020, 1, 2, 3, 4, 5));
    return file;
  }

  List<String> stagedFiles(String id) =>
      Directory(storage.stagingDir(id))
          .listSync()
          .map((e) => p.basename(e.path))
          .toList()
        ..sort();

  test('a clean photo stages all three files and saves', () async {
    final source = await photo('shirt.jpg', renderScene(navyOnLight()).jpeg());

    final staged = await runner.stage(source.path);

    expect(staged.status, CutoutStatus.ok);
    expect(staged.isCutout, isTrue);
    expect(staged.previewPath, 'staging/${staged.id}/display.png');
    expect(File(storage.absolute(staged.previewPath!)).existsSync(), isTrue);
    expect(stagedFiles(staged.id), [...PieceFiles.all]..sort());
    final display = img.decodePng(
      File(p.join(storage.stagingDir(staged.id), PieceFiles.display))
          .readAsBytesSync(),
    )!;
    expect(display.numChannels, 4);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final item = await WardrobeRepository(
      db,
      storage,
    ).addFromStaged(staged, category: ClothingCategory.top);
    expect(item.id, staged.id);
    expect(File(storage.absolute(item.imagePath)).existsSync(), isTrue);
    expect(item.analysisVersion, analysisVersion, reason: 'analyzed on Save');
  });

  test(
    'the stored hash is the staged original\'s and catches re-adds',
    () async {
      final scene = renderScene(navyOnLight());
      Uint8List encode([void Function(img.ExifData exif)? edit]) {
        final image = scene.toImage();
        edit?.call(image.exif);
        return img.encodeJpg(image);
      }

      final source = await photo('shirt.jpg', encode());
      final staged = await runner.stage(source.path);
      expect(staged.status, CutoutStatus.ok);
      final stagedHash = photoHash(
        File(p.join(storage.stagingDir(staged.id), PieceFiles.original))
            .readAsBytesSync(),
      );

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = WardrobeRepository(db, storage);
      final item = await repo.addFromStaged(
        staged,
        category: ClothingCategory.top,
      );
      Future<String?> stored() async {
        final t = db.clothingItems;
        final row = await (db.selectOnly(
          t,
        )..addColumns([t.photoHash])).getSingle();
        return row.read(t.photoHash);
      }

      final moved = File(storage.absolute(item.originalPath)).readAsBytesSync();
      expect(photoHash(moved), stagedHash);
      expect(await stored(), stagedHash);

      // A row from before the hash column gets the same value back.
      await db
          .update(db.clothingItems)
          .write(const ClothingItemsCompanion(photoHash: Value(null)));
      expect(await stored(), isNull);
      await WardrobeRepository(db, storage).backfillPhotoHashes();
      expect(await stored(), stagedHash);

      final again = await runner.stage(source.path);
      final exifOnly = await photo(
        'copy.jpg',
        encode((exif) => exif.imageIfd['Make'] = img.IfdValueAscii('Phone')),
      );
      final other = await photo('white.jpg', renderScene(whiteOnDark()).jpeg());
      expect(await repo.isDuplicate(again), isTrue);
      expect(await repo.isDuplicate(await runner.stage(exifOnly.path)), isTrue);
      expect(await repo.isDuplicate(await runner.stage(other.path)), isFalse);
    },
  );

  test('a low-contrast photo stages only the preview original', () async {
    final source = await photo('grey.jpg', renderScene(greyOnGrey()).jpeg());

    final staged = await runner.stage(source.path);

    expect(staged.status, CutoutStatus.lowContrast);
    expect(staged.isCutout, isFalse);
    expect(staged.previewPath, 'staging/${staged.id}/original.jpg');
    expect(stagedFiles(staged.id), [PieceFiles.original]);
  });

  test('a junk file is unreadable and stages nothing', () async {
    final source = await photo(
      'junk.jpg',
      Uint8List.fromList(List.generate(4096, (i) => (i * 37) & 0xff)),
    );

    final staged = await runner.stage(source.path);

    expect(staged.status, CutoutStatus.unreadable);
    expect(staged.previewPath, isNull);
    expect(stagedFiles(staged.id), isEmpty);
  });

  test('a missing file is unreadable, not an exception', () async {
    final staged = await runner.stage(p.join(photos.path, 'gone.jpg'));

    expect(staged.status, CutoutStatus.unreadable);
    expect(staged.previewPath, isNull);
  });

  test('the source photo is left untouched', () async {
    final bytes = renderScene(navyOnLight()).jpeg();
    final source = await photo('mine.jpg', bytes);
    final before = source.lastModifiedSync();

    await runner.stage(source.path);

    expect(source.readAsBytesSync(), bytes);
    expect(source.lastModifiedSync(), before);
  });

  test('hasFiles is true only while every file Save needs is staged', () async {
    final source = await photo('shirt.jpg', renderScene(navyOnLight()).jpeg());
    final staged = await runner.stage(source.path);
    expect(await runner.hasFiles(staged), isTrue);

    await File(p.join(storage.stagingDir(staged.id), PieceFiles.thumbnail))
        .delete();
    expect(await runner.hasFiles(staged), isFalse);

    final failed = await runner.stage(
      (await photo('grey.jpg', renderScene(greyOnGrey()).jpeg())).path,
    );
    expect(await runner.hasFiles(failed), isFalse, reason: 'preview only');
  });

  test('discard removes the staging folder', () async {
    final source = await photo('grey.jpg', renderScene(greyOnGrey()).jpeg());
    final staged = await runner.stage(source.path);
    expect(Directory(storage.stagingDir(staged.id)).existsSync(), isTrue);

    await runner.discard(staged);

    expect(Directory(storage.stagingDir(staged.id)).existsSync(), isFalse);
    expect(source.existsSync(), isTrue);
  });

  test('each run gets a fresh uuid', () async {
    final a = await runner.stage(p.join(photos.path, 'gone.jpg'));
    final b = await runner.stage(p.join(photos.path, 'gone.jpg'));

    expect(a.id, isNot(b.id));
    expect(
      a.id,
      matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab]')),
    );
  });
}
