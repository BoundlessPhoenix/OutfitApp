import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/storage/app_storage.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late AppStorage storage;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('app_storage_test');
    storage = AppStorage(root.path);
  });

  tearDown(() => root.delete(recursive: true));

  Future<File> touch(String path) async =>
      File(path).create(recursive: true).then((f) => f.writeAsString('x'));

  test('lays out the database and piece folders under the root', () {
    expect(storage.databasePath, p.join(root.path, 'outfit_app.sqlite'));
    expect(storage.stagingDir('a1'), p.join(root.path, 'staging', 'a1'));
    expect(storage.itemDir('a1'), p.join(root.path, 'wardrobe', 'a1'));
  });

  test('stored paths are relative POSIX and resolve under the root', () {
    final rel = storage.itemRelativePath('a1', PieceFiles.display);
    expect(rel, 'wardrobe/a1/display.png');
    expect(
      storage.absolute(rel),
      p.join(root.path, 'wardrobe', 'a1', 'display.png'),
    );
  });

  test('rejects ids that could escape their folder', () {
    for (final bad in ['', '.', '..', '../x', r'a\b', 'a/b']) {
      expect(() => storage.itemDir(bad), throwsArgumentError, reason: bad);
      expect(() => storage.stagingDir(bad), throwsArgumentError, reason: bad);
    }
  });

  test('sweepStaging removes only staging/', () async {
    await touch(p.join(storage.stagingDir('s1'), PieceFiles.display));
    final kept = await touch(p.join(storage.itemDir('w1'), PieceFiles.display));
    final db = await touch(storage.databasePath);

    await storage.sweepStaging();

    expect(Directory(storage.stagingRoot).existsSync(), isFalse);
    expect(kept.existsSync(), isTrue);
    expect(db.existsSync(), isTrue);
  });

  test('sweepStaging is a no-op without a staging folder', () async {
    await storage.sweepStaging();
    expect(Directory(storage.stagingRoot).existsSync(), isFalse);
  });

  test('createStagingDir starts empty and discardStaging removes it', () async {
    await touch(p.join(storage.stagingDir('s1'), 'leftover.png'));

    final dir = await storage.createStagingDir('s1');
    expect(dir.listSync(), isEmpty);

    await storage.discardStaging('s1');
    expect(dir.existsSync(), isFalse);
  });

  test('deleteItemFiles removes one piece and leaves the others', () async {
    await touch(p.join(storage.itemDir('w1'), PieceFiles.display));
    final other = await touch(
      p.join(storage.itemDir('w2'), PieceFiles.display),
    );

    await storage.deleteItemFiles('w1');

    expect(Directory(storage.itemDir('w1')).existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });
}
