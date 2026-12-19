import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/database/connection.dart';
import 'package:outfit_app/data/database/converters.dart';
import 'package:outfit_app/data/storage/app_storage.dart';
import 'package:outfit_app/data/storage/photo_hash.dart';
import 'package:outfit_app/data/storage/staged_piece.dart';
import 'package:outfit_app/data/wardrobe_repository.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_engine/outfit_engine.dart';
import 'package:path/path.dart' as p;

import '../../drift/app_database/generated/schema.dart';
import '../../drift/app_database/generated/schema_v1.dart' as v1;

ClothingItem _piece(
  String id,
  ClothingCategory category,
  DateTime createdAt, [
  DateTime? updatedAt,
]) => ClothingItem(
  id: id,
  category: category,
  imagePath: p.posix.join('wardrobe', id, PieceFiles.display),
  thumbnailPath: p.posix.join('wardrobe', id, PieceFiles.thumbnail),
  originalPath: p.posix.join('wardrobe', id, PieceFiles.original),
  createdAt: createdAt,
  updatedAt: updatedAt ?? createdAt,
);

// a and b are the same photo added twice, as v1 builds allowed.
final _v1Pieces = [
  _piece(
    'a',
    ClothingCategory.top,
    DateTime.utc(2026, 12, 8, 9, 15, 30, 123, 456),
  ),
  _piece('b', ClothingCategory.top, DateTime.utc(2026, 12, 8, 9, 16, 2, 0, 1)),
  _piece(
    'c',
    ClothingCategory.dress,
    DateTime.utc(2026, 12, 7, 18),
    DateTime.utc(2026, 12, 9, 8, 30, 0, 500),
  ),
];

const _v1Settings = {'outfits.index': '4', 'outfits.seed': '305419896'};

// The row as a v1 build stored it: UTC dates as ISO text, categories as codes.
Map<String, Object?> _v1Row(ClothingItem piece) => {
  'id': piece.id,
  'category': const ClothingCategoryConverter().toSql(piece.category),
  'image_path': piece.imagePath,
  'thumbnail_path': piece.thumbnailPath,
  'original_path': piece.originalPath,
  'created_at': piece.createdAt.toIso8601String(),
  'updated_at': piece.updatedAt.toIso8601String(),
};

Future<void> _insertV1Data(
  Future<void> Function(String sql, List<Object?> args) execute,
) async {
  for (final piece in _v1Pieces) {
    final row = _v1Row(piece);
    await execute(
      'INSERT INTO clothing_items (${row.keys.join(', ')}) '
      'VALUES (${List.filled(row.length, '?').join(', ')})',
      row.values.toList(),
    );
  }
  for (final MapEntry(:key, :value) in _v1Settings.entries) {
    await execute('INSERT INTO app_settings ("key", value) VALUES (?, ?)', [
      key,
      value,
    ]);
  }
}

/// The v1 fixture data, opened (and so migrated) by the v2 app.
Future<AppDatabase> _openUpgradedV1(SchemaVerifier verifier) async {
  final schema = await verifier.schemaAt(1);
  await _insertV1Data(
    (sql, args) async => schema.rawDatabase.execute(sql, args),
  );
  return AppDatabase(schema.newConnection());
}

Future<void> _writeV1File(AppStorage storage) async {
  final old = v1.DatabaseAtV1(NativeDatabase(File(storage.databasePath)));
  try {
    await _insertV1Data(old.customStatement);
    expect(await _userVersion(old), 1);
  } finally {
    await old.close();
  }
}

// Crashes right after the first statement containing [failAfter].
class _CrashingDatabase extends AppDatabase {
  _CrashingDatabase(super.e, this.failAfter);

  final String failAfter;
  var crashed = false;

  Never _crash() {
    crashed = true;
    throw StateError('simulated crash after $failAfter');
  }

  @override
  Future<void> customStatement(String statement, [List<Object?>? args]) async {
    await super.customStatement(statement, args);
    if (!crashed && statement.toLowerCase().contains(failAfter)) _crash();
  }

  // drift ignores errors from its user_version pragma, so crash before commit.
  @override
  Future<T> transaction<T>(
    Future<T> Function() action, {
    bool requireNew = false,
  }) => super.transaction(() async {
    final result = await action();
    if (crashed) _crash();
    return result;
  }, requireNew: requireNew);
}

Future<int> _userVersion(GeneratedDatabase db) async =>
    (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
      'user_version',
    );

Future<void> _expectV1DataIntact(
  AppDatabase db, {
  Map<String, String> hashes = const {},
}) async {
  final rows = await db
      .customSelect('SELECT * FROM clothing_items ORDER BY id')
      .get();
  expect(rows.map((r) => r.data).toList(), [
    for (final piece in _v1Pieces)
      {
        ..._v1Row(piece),
        'photo_hash': hashes[piece.id],
        'type_code': null,
        'analysis': null,
        'analysis_version': null,
      },
  ]);
  expect(
    await (db.select(
      db.clothingItems,
    )..orderBy([(t) => OrderingTerm(expression: t.id)])).get(),
    _v1Pieces,
  );
  final settings = await db
      .customSelect('SELECT "key", value FROM app_settings ORDER BY "key"')
      .get();
  expect({
    for (final row in settings)
      row.read<String>('key'): row.read<String>('value'),
  }, _v1Settings);
  expect(await db.select(db.savedOutfits).get(), isEmpty);
}

Future<void> _expectPlainPhotoHashIndex(AppDatabase db) async {
  Future<List<String>> columnsOf(String index) async => [
    for (final row
        in await db.customSelect("PRAGMA index_info('$index')").get())
      row.read<String>('name'),
  ];

  final indexes = await db
      .customSelect("PRAGMA index_list('clothing_items')")
      .get();
  final photoIndex = indexes.singleWhere(
    (r) => r.read<String>('name') == 'clothing_items_photo_hash',
  );
  expect(photoIndex.read<int>('unique'), 0);
  expect(await columnsOf('clothing_items_photo_hash'), ['photo_hash']);
  for (final unique in indexes.where((r) => r.read<int>('unique') == 1)) {
    expect(
      await columnsOf(unique.read<String>('name')),
      isNot(contains('photo_hash')),
    );
  }
  final table = await db
      .customSelect(
        "SELECT sql FROM sqlite_master WHERE type = 'table' "
        "AND name = 'clothing_items'",
      )
      .getSingle();
  expect(table.read<String>('sql').toUpperCase(), isNot(contains('UNIQUE')));
}

Future<void> _insertWithHash(AppDatabase db, String id, String hash) => db
    .into(db.clothingItems)
    .insert(
      ClothingItemsCompanion.insert(
        id: id,
        category: ClothingCategory.shoes,
        imagePath: p.posix.join('wardrobe', id, PieceFiles.display),
        thumbnailPath: p.posix.join('wardrobe', id, PieceFiles.thumbnail),
        originalPath: p.posix.join('wardrobe', id, PieceFiles.original),
        createdAt: DateTime.utc(2026, 12, 18),
        updatedAt: DateTime.utc(2026, 12, 18),
        photoHash: Value(hash),
      ),
    );

Future<int> _countWithHash(AppDatabase db, String hash) async =>
    (await (db.select(
      db.clothingItems,
    )..where((t) => t.photoHash.equals(hash))).get()).length;

void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('schema v1 upgrade', () {
    test('keeps every v1 row and setting, duplicates included', () async {
      final db = await _openUpgradedV1(verifier);
      addTearDown(db.close);

      await _expectV1DataIntact(db);
      expect(await _userVersion(db), 4);
    });

    test('adds a plain index, so equal hashes are allowed', () async {
      final db = await _openUpgradedV1(verifier);
      addTearDown(db.close);

      await _expectPlainPhotoHashIndex(db);
      final updated = await db.customUpdate(
        "UPDATE clothing_items SET photo_hash = 'same' WHERE id IN ('a', 'b')",
        updates: {db.clothingItems},
      );
      expect(updated, 2);
      await _insertWithHash(db, 'd', 'same');
      expect(await _countWithHash(db, 'same'), 3);
    });

    test('a fresh database gets the same index', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await _expectPlainPhotoHashIndex(db);
      await _insertWithHash(db, 'x', 'same');
      await _insertWithHash(db, 'y', 'same');
      expect(await _countWithHash(db, 'same'), 2);
      expect(await _userVersion(db), 4);
    });

    test('an on-disk v1 database upgrades in place and reopens', () async {
      final root = await Directory.systemTemp.createTemp('photo_hash_mig');
      addTearDown(() => root.delete(recursive: true));
      final storage = AppStorage(root.path);
      await _writeV1File(storage);

      final upgraded = AppDatabase(openAppDatabaseConnection(storage));
      try {
        await _expectV1DataIntact(upgraded);
        await _expectPlainPhotoHashIndex(upgraded);
        expect(await _userVersion(upgraded), 4);
      } finally {
        await upgraded.close();
      }

      final reopened = AppDatabase(openAppDatabaseConnection(storage));
      try {
        await _expectV1DataIntact(reopened);
        expect(await _userVersion(reopened), 4);
      } finally {
        await reopened.close();
      }
    });
  });

  group('a crash mid-upgrade', () {
    for (final failAfter in [
      'alter table',
      'create index',
      'create table',
      'analysis_version',
      'pragma user_version',
    ]) {
      test('after "$failAfter" leaves v1 as it was, then upgrades', () async {
        final root = await Directory.systemTemp.createTemp('photo_hash_crash');
        addTearDown(() => root.delete(recursive: true));
        final storage = AppStorage(root.path);
        await _writeV1File(storage);

        final crashing = _CrashingDatabase(
          openAppDatabaseConnection(storage),
          failAfter,
        );
        try {
          await expectLater(
            crashing.customSelect('SELECT 1').get(),
            throwsA(predicate((e) => '$e'.contains('simulated crash'))),
          );
          expect(crashing.crashed, isTrue);
        } finally {
          await crashing.close();
        }

        // Read as-is: no migration runs and user_version isn't touched.
        final raw = v1.DatabaseAtV1(
          NativeDatabase(File(storage.databasePath), enableMigrations: false),
        );
        try {
          Future<List<String>> names(String pragma) async => [
            for (final row in await raw.customSelect(pragma).get())
              row.read<String>('name'),
          ];
          expect(await _userVersion(raw), 1);
          expect(
            await names("PRAGMA table_info('clothing_items')"),
            isNot(contains('photo_hash')),
          );
          expect(
            await names("PRAGMA index_list('clothing_items')"),
            isNot(contains('clothing_items_photo_hash')),
          );
          expect(
            await names('PRAGMA table_list'),
            isNot(contains('saved_outfits')),
          );
          final rows = await raw
              .customSelect('SELECT * FROM clothing_items ORDER BY id')
              .get();
          expect(rows.map((r) => r.data).toList(), [
            for (final piece in _v1Pieces) _v1Row(piece),
          ]);
        } finally {
          await raw.close();
        }

        final upgraded = AppDatabase(openAppDatabaseConnection(storage));
        try {
          await _expectV1DataIntact(upgraded);
          await _expectPlainPhotoHashIndex(upgraded);
          expect(await _userVersion(upgraded), 4);
        } finally {
          await upgraded.close();
        }
      });
    }
  });

  group('backfill after the upgrade', () {
    // a and b share this original; c's folder is gone.
    final photo = List<int>.generate(512, (i) => (i * 7) & 0xff);
    late Directory root;
    late AppStorage storage;
    late AppDatabase db;
    late WardrobeRepository repo;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('photo_hash_backfill');
      storage = AppStorage(root.path);
      for (final id in ['a', 'b']) {
        for (final name in PieceFiles.all) {
          final file = File(p.join(storage.itemDir(id), name));
          await file.create(recursive: true);
          await file.writeAsBytes(
            name == PieceFiles.original ? photo : utf8.encode('$id/$name'),
          );
          await file.setLastModified(DateTime(2026, 12, 8, 9));
        }
      }
      db = await _openUpgradedV1(verifier);
      repo = WardrobeRepository(db, storage);
    });

    tearDown(() async {
      await db.close();
      await root.delete(recursive: true);
    });

    // Every file under [dir] as (hash, mtime), so any write or touch shows.
    Map<String, (String, DateTime)> files(String dir) => {
      for (final file in Directory(dir).listSync(recursive: true))
        if (file is File)
          p.relative(file.path, from: root.path): (
            photoHash(file.readAsBytesSync()),
            file.lastModifiedSync(),
          ),
    };

    Future<StagedPiece> stage(String id, List<int> original) async {
      final dir = await storage.createStagingDir(id);
      for (final name in PieceFiles.all) {
        await File(p.join(dir.path, name)).writeAsBytes(
          name == PieceFiles.original ? original : utf8.encode('$id/$name'),
        );
      }
      return StagedPiece(id: id);
    }

    test('gives duplicates equal hashes and leaves c NULL', () async {
      final before = files(root.path);

      await repo.backfillPhotoHashes();

      final hash = photoHash(photo);
      await _expectV1DataIntact(db, hashes: {'a': hash, 'b': hash});
      expect(files(root.path), before);
    });

    test('refuses a re-add of the shared photo, accepts a new one', () async {
      final wardrobe = files(storage.wardrobeRoot);
      final copy = await stage('copy', photo);
      final staged = files(storage.stagingDir('copy'));

      expect(await repo.isDuplicate(copy), isTrue);
      await expectLater(
        repo.addFromStaged(copy, category: ClothingCategory.bottom),
        throwsA(isA<DuplicatePieceException>()),
      );

      expect(files(storage.stagingDir('copy')), staged);
      expect(Directory(storage.itemDir('copy')).existsSync(), isFalse);
      expect(files(storage.wardrobeRoot), wardrobe);
      final hash = photoHash(photo);
      await _expectV1DataIntact(db, hashes: {'a': hash, 'b': hash});

      final item = await repo.addFromStaged(
        await stage('fresh', [1, 2, 3]),
        category: ClothingCategory.shoes,
      );
      final row = await db
          .customSelect(
            "SELECT photo_hash FROM clothing_items WHERE id = 'fresh'",
          )
          .getSingle();
      expect(item.id, 'fresh');
      expect(row.read<String>('photo_hash'), photoHash([1, 2, 3]));
      expect(await db.select(db.clothingItems).get(), hasLength(4));
    });
  });
}
