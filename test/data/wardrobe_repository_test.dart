import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/imaging/piece_analyzer.dart';
import 'package:outfit_app/data/saved_outfits_repository.dart';
import 'package:outfit_app/data/storage/analyze_files.dart';
import 'package:outfit_app/data/storage/app_storage.dart';
import 'package:outfit_app/data/storage/photo_hash.dart';
import 'package:outfit_app/data/storage/staged_piece.dart';
import 'package:outfit_app/data/wardrobe_repository.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_engine/outfit_engine.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late AppStorage storage;
  late AppDatabase db;
  late WardrobeRepository repo;
  late DateTime now;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('wardrobe_repo_test');
    storage = AppStorage(root.path);
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime.utc(2026, 12, 7, 9, 0, 0, 123, 456);
    repo = WardrobeRepository(db, storage, clock: () => now);
  });

  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  // Each id gets its own photo unless [photo] gives the original's text.
  Future<StagedPiece> stage(String id, {String? photo}) async {
    final dir = await storage.createStagingDir(id);
    for (final name in PieceFiles.all) {
      final text = name == PieceFiles.original && photo != null
          ? photo
          : '$id/$name';
      await File(p.join(dir.path, name)).writeAsString(text);
    }
    return StagedPiece(id: id);
  }

  Future<ClothingItem> add(String id, ClothingCategory category) async =>
      repo.addFromStaged(await stage(id), type: GarmentType.of(category).first);

  String hashOf(String photo) => photoHash(utf8.encode(photo));

  Map<String, String> stagedFiles(String id) => {
    for (final file in Directory(storage.stagingDir(id)).listSync())
      p.basename(file.path): File(file.path).readAsStringSync(),
  };

  Future<Map<String, String?>> storedHashes() async {
    final t = db.clothingItems;
    final rows = await (db.selectOnly(
      t,
    )..addColumns([t.id, t.photoHash])).get();
    return {for (final row in rows) row.read(t.id)!: row.read(t.photoHash)};
  }

  // A row saved without its files, as an older build or another save left it.
  Future<void> insertRow(String id, {String? hash}) => db
      .into(db.clothingItems)
      .insert(
        ClothingItemsCompanion.insert(
          id: id,
          category: ClothingCategory.top,
          imagePath: storage.itemRelativePath(id, PieceFiles.display),
          thumbnailPath: storage.itemRelativePath(id, PieceFiles.thumbnail),
          originalPath: storage.itemRelativePath(id, PieceFiles.original),
          createdAt: now,
          updatedAt: now,
          photoHash: Value(hash),
        ),
      );

  Future<void> writeOriginal(String id, String photo) async {
    final file = File(p.join(storage.itemDir(id), PieceFiles.original));
    await file.create(recursive: true);
    await file.writeAsString(photo);
  }

  group('addFromStaged', () {
    test('moves the files and inserts the row with relative paths', () async {
      final item = await add('p1', ClothingCategory.top);

      expect(item.imagePath, 'wardrobe/p1/display.png');
      expect(item.thumbnailPath, 'wardrobe/p1/thumb.png');
      expect(item.originalPath, 'wardrobe/p1/original.jpg');
      expect(item.createdAt, now);
      expect(item.updatedAt, now);
      expect(Directory(storage.stagingDir('p1')).existsSync(), isFalse);
      for (final path in [
        item.imagePath,
        item.thumbnailPath,
        item.originalPath,
      ]) {
        expect(File(storage.absolute(path)).existsSync(), isTrue, reason: path);
      }
      expect(
        File(storage.absolute(item.imagePath)).readAsStringSync(),
        'p1/display.png',
      );
      expect(await repo.getItem('p1'), item);
    });

    test('a failed insert leaves no wardrobe folder', () async {
      // A row with the same id makes the insert fail after the move.
      await add('p1', ClothingCategory.top);
      await storage.deleteItemFiles('p1');
      final staged = await stage('p1', photo: 'another photo');

      await expectLater(
        repo.addFromStaged(staged, type: GarmentType.sneakers),
        throwsA(isA<SqliteException>()),
      );

      expect(Directory(storage.itemDir('p1')).existsSync(), isFalse);
      expect(
        File(p.join(storage.stagingDir('p1'), PieceFiles.display)).existsSync(),
        isTrue,
        reason: 'files go back to staging so Save can be retried',
      );
      expect((await repo.getItem('p1'))!.category, ClothingCategory.top);
    });

    test('refuses a staged piece with a missing file', () async {
      final staged = await stage('p1');
      await File(p.join(storage.stagingDir('p1'), PieceFiles.thumbnail))
          .delete();

      await expectLater(
        repo.addFromStaged(staged, type: GarmentType.tShirt),
        throwsStateError,
      );
      expect(Directory(storage.itemDir('p1')).existsSync(), isFalse);
      expect(await repo.getItem('p1'), isNull);
    });

    test('never overwrites an existing wardrobe folder', () async {
      final existing = File(p.join(storage.itemDir('p1'), PieceFiles.display));
      await existing.create(recursive: true);
      await existing.writeAsString('keep me');

      await expectLater(
        repo.addFromStaged(await stage('p1'), type: GarmentType.tShirt),
        throwsStateError,
      );
      expect(existing.readAsStringSync(), 'keep me');
      expect(await repo.getItem('p1'), isNull);
    });
  });

  test('watchItems emits body order, newest first, then id', () async {
    final t0 = now;
    now = t0;
    await add('shoes-a', ClothingCategory.shoes);
    await add('top-old', ClothingCategory.top);
    now = t0.add(const Duration(milliseconds: 1));
    await add('top-new', ClothingCategory.top);
    await add('coat', ClothingCategory.outerwear);
    await add('top-b', ClothingCategory.top);
    await add('top-a', ClothingCategory.top);

    final items = await repo.watchItems().first;

    expect(items.map((i) => i.id), [
      'coat',
      'top-a',
      'top-b',
      'top-new',
      'top-old',
      'shoes-a',
    ]);
  });

  test('watchItems emits again after a change', () async {
    final emitted = <List<String>>[];
    final sub = repo.watchItems().listen(
      (items) => emitted.add([for (final i in items) i.id]),
    );
    addTearDown(sub.cancel);
    await pumpEventQueue();

    await add('p1', ClothingCategory.top);
    await pumpEventQueue();
    await repo.deleteItem('p1');
    await pumpEventQueue();

    expect(emitted, [
      <String>[],
      ['p1'],
      <String>[],
    ]);
  });

  test(
    'updateType sets the type and its category, bumping updatedAt',
    () async {
      final created = await add('p1', ClothingCategory.top);
      now = now.add(const Duration(seconds: 5, microseconds: 7));

      final updated = await repo.updateType('p1', GarmentType.workDress);

      expect(
        updated,
        created.copyWith(
          category: ClothingCategory.dress,
          typeCode: 'work-dress',
          updatedAt: now,
        ),
      );
      expect(await repo.getItem('p1'), updated);
    },
  );

  test('updateType returns null for a missing piece', () async {
    expect(await repo.updateType('nope', GarmentType.tShirt), isNull);
  });

  test('deleteItem removes only its row, folder and outfits', () async {
    await add('p1', ClothingCategory.top);
    final other = await add('p2', ClothingCategory.bottom);
    final saved = SavedOutfitsRepository(db, clock: () => now);
    await saved.save(['p1', 'p2']);
    await saved.save(['p11', 'p2']);
    await saved.save(['p2', 'p3']);

    await repo.deleteItem('p1');

    expect(await repo.getItem('p1'), isNull);
    expect(Directory(storage.itemDir('p1')).existsSync(), isFalse);
    expect(await repo.getItem('p2'), other);
    expect(File(storage.absolute(other.imagePath)).existsSync(), isTrue);
    expect(await saved.watchIds().first, ['p11,p2', 'p2,p3']);
  });

  test('a failed deleteItem keeps the saved outfits wearing it', () async {
    await add('p1', ClothingCategory.top);
    final saved = SavedOutfitsRepository(db, clock: () => now);
    await saved.save(['p1', 'p2']);
    await db.customStatement(
      "CREATE TRIGGER t BEFORE DELETE ON clothing_items BEGIN SELECT RAISE(ABORT,'full'); END",
    );

    await expectLater(repo.deleteItem('p1'), throwsA(isA<SqliteException>()));
    expect(await saved.watchIds().first, ['p1,p2']);
  });

  test('stores the pinned category and type codes', () async {
    await repo.addFromStaged(await stage('p1'), type: GarmentType.chinos);
    final row = await db
        .customSelect(
          "SELECT category, type_code FROM clothing_items WHERE id = 'p1'",
        )
        .getSingle();
    expect(row.read<String>('category'), 'bottom');
    expect(row.read<String>('type_code'), 'chinos-or-khakis');
  });

  group('duplicate photos', () {
    test('an add stores the hash of the moved original', () async {
      final item = await add('p1', ClothingCategory.top);

      final moved = File(storage.absolute(item.originalPath)).readAsBytesSync();
      expect(await storedHashes(), {'p1': photoHash(moved)});
      expect(photoHash(moved), hashOf('p1/original.jpg'));
    });

    test('a saved photo is refused in every category', () async {
      await add('p1', ClothingCategory.top);
      final staged = await stage('p2', photo: 'p1/original.jpg');
      final before = stagedFiles('p2');

      expect(await repo.isDuplicate(staged), isTrue);
      for (final category in ClothingCategory.values) {
        await expectLater(
          repo.addFromStaged(staged, type: GarmentType.of(category).first),
          throwsA(isA<DuplicatePieceException>()),
          reason: category.name,
        );
      }

      expect(stagedFiles('p2'), before);
      expect(Directory(storage.itemDir('p2')).existsSync(), isFalse);
      expect((await storedHashes()).keys, ['p1']);
    });

    test('the pre-check refuses before any file moves', () async {
      await insertRow('saved', hash: hashOf('same photo'));
      final staged = await stage('p2', photo: 'same photo');
      final before = stagedFiles('p2');

      await expectLater(
        repo.addFromStaged(staged, type: GarmentType.sneakers),
        throwsA(isA<DuplicatePieceException>()),
      );

      expect(
        Directory(storage.wardrobeRoot).existsSync(),
        isFalse,
        reason: 'nothing was moved into wardrobe/',
      );
      expect(stagedFiles('p2'), before);
      expect((await storedHashes()).keys, ['saved']);
    });

    test(
      'isDuplicate is false for a new photo or a missing original',
      () async {
        await add('p1', ClothingCategory.top);
        final staged = await stage('p2');
        expect(await repo.isDuplicate(staged), isFalse);

        await File(p.join(storage.stagingDir('p2'), PieceFiles.original))
            .delete();
        expect(await repo.isDuplicate(staged), isFalse);
      },
    );

    test('an original that cannot be hashed is not saved', () async {
      final blind = WardrobeRepository(
        db,
        storage,
        hashFiles: (paths) async => [for (final _ in paths) null],
      );
      final staged = await stage('p1');

      await expectLater(
        blind.addFromStaged(staged, type: GarmentType.tShirt),
        throwsStateError,
      );
      expect(Directory(storage.itemDir('p1')).existsSync(), isFalse);
      expect(stagedFiles('p1'), hasLength(PieceFiles.all.length));
      expect(await storedHashes(), isEmpty);
    });

    test('a deleted piece\'s photo can be added again', () async {
      await add('p1', ClothingCategory.top);
      await repo.deleteItem('p1');

      final again = await repo.addFromStaged(
        await stage('p2', photo: 'p1/original.jpg'),
        type: GarmentType.sneakers,
      );

      expect(again.id, 'p2');
      expect(await storedHashes(), {'p2': hashOf('p1/original.jpg')});
    });

    test('a duplicate saved after the preview check is refused', () async {
      final staged = await stage('p2', photo: 'shared');
      final before = stagedFiles('p2');
      expect(await repo.isDuplicate(staged), isFalse);

      await insertRow('rival', hash: hashOf('shared'));
      await expectLater(
        repo.addFromStaged(staged, type: GarmentType.tShirt),
        throwsA(isA<DuplicatePieceException>()),
      );

      expect(stagedFiles('p2'), before);
      expect(Directory(storage.itemDir('p2')).existsSync(), isFalse);
      expect(await storedHashes(), {'rival': hashOf('shared')});
    });

    test(
      'the save transaction refuses a duplicate that won the race',
      () async {
        final racing = _HookedRepository(
          db,
          storage,
          beforeInsert: (_) => insertRow('rival', hash: hashOf('shared')),
        );
        final staged = await stage('p2', photo: 'shared');
        final before = stagedFiles('p2');

        await expectLater(
          racing.addFromStaged(staged, type: GarmentType.tShirt),
          throwsA(isA<DuplicatePieceException>()),
        );

        expect(stagedFiles('p2'), before, reason: 'files are back in staging');
        expect(Directory(storage.itemDir('p2')).existsSync(), isFalse);
        expect(await storedHashes(), {'rival': hashOf('shared')});
      },
    );

    test('two saves of one photo at once keep exactly one', () async {
      final arrived = <String>[];
      final bothArrived = Completer<void>();
      final racing = _HookedRepository(
        db,
        storage,
        beforeInsert: (item) async {
          arrived.add(item.id);
          if (arrived.length == 2) bothArrived.complete();
          await bothArrived.future;
        },
      );
      Future<Object> outcome(StagedPiece staged) => racing
          .addFromStaged(staged, type: GarmentType.tShirt)
          .then<Object>((item) => item.id, onError: (Object error) => error);

      final results = await Future.wait([
        outcome(await stage('p2', photo: 'shared')),
        outcome(await stage('p3', photo: 'shared')),
      ]);

      expect(arrived, unorderedEquals(['p2', 'p3']));
      expect(results.whereType<DuplicatePieceException>(), hasLength(1));
      final winner = results.whereType<String>().single;
      final loser = winner == 'p2' ? 'p3' : 'p2';
      expect(await storedHashes(), {winner: hashOf('shared')});
      expect(Directory(storage.itemDir(winner)).existsSync(), isTrue);
      expect(Directory(storage.itemDir(loser)).existsSync(), isFalse);
      expect(stagedFiles(loser), hasLength(PieceFiles.all.length));
    });
  });

  group('backfillPhotoHashes', () {
    test('fills NULL hashes from the stored originals only', () async {
      await insertRow('a');
      await insertRow('b');
      await insertRow('c');
      await insertRow('kept', hash: 'kept-hash');
      await writeOriginal('a', 'photo 1');
      await writeOriginal('b', 'photo 1');
      await writeOriginal('c', 'photo 2');
      await writeOriginal('kept', 'photo 3');

      await repo.backfillPhotoHashes();

      expect(await storedHashes(), {
        'a': hashOf('photo 1'),
        'b': hashOf('photo 1'),
        'c': hashOf('photo 2'),
        'kept': 'kept-hash',
      });
    });

    test('a missing or unreadable original stays NULL', () async {
      await insertRow('missing');
      await insertRow('folder');
      await insertRow('ok');
      await Directory(p.join(storage.itemDir('folder'), PieceFiles.original))
          .create(recursive: true);
      await writeOriginal('ok', 'photo');

      await expectLater(repo.backfillPhotoHashes(), completes);

      expect(await storedHashes(), {
        'missing': null,
        'folder': null,
        'ok': hashOf('photo'),
      });
      expect(
        Directory(p.join(storage.itemDir('folder'), PieceFiles.original))
            .existsSync(),
        isTrue,
      );
    });

    test('never overwrites a hash written while it was hashing', () async {
      await insertRow('a');
      await insertRow('b');
      await writeOriginal('a', 'photo a');
      await writeOriginal('b', 'photo b');
      final backfill = WardrobeRepository(
        db,
        storage,
        hashFiles: (paths) async {
          await (db.update(
            db.clothingItems,
          )..where((t) => t.id.equals('a'))).write(
            const ClothingItemsCompanion(photoHash: Value('meanwhile')),
          );
          return hashFiles(paths);
        },
      );

      await backfill.backfillPhotoHashes();

      expect(await storedHashes(), {'a': 'meanwhile', 'b': hashOf('photo b')});
    });

    test('runs once per repository and again in a new one', () async {
      final calls = <List<String>>[];
      Future<List<String?>> counting(List<String> paths) {
        calls.add(paths);
        return hashFiles(paths);
      }

      int backfills() => calls
          .where((paths) => p.isWithin(storage.wardrobeRoot, paths.first))
          .length;
      await insertRow('gone');
      final first = WardrobeRepository(db, storage, hashFiles: counting);

      await first.backfillPhotoHashes();
      await first.backfillPhotoHashes();
      expect(await first.isDuplicate(await stage('p1')), isFalse);
      await first.addFromStaged(await stage('p2'), type: GarmentType.tShirt);
      expect(backfills(), 1);
      expect((await storedHashes())['gone'], isNull);

      await WardrobeRepository(
        db,
        storage,
        hashFiles: counting,
      ).backfillPhotoHashes();
      expect(backfills(), 2, reason: 'a new app run retries a NULL row');
    });

    test('does not hash anything when no row is NULL', () async {
      var calls = 0;
      Future<List<String?>> counting(List<String> paths) {
        calls++;
        return hashFiles(paths);
      }

      await WardrobeRepository(
        db,
        storage,
        hashFiles: counting,
      ).backfillPhotoHashes();
      await insertRow('a', hash: 'a-hash');
      await WardrobeRepository(
        db,
        storage,
        hashFiles: counting,
      ).backfillPhotoHashes();

      expect(calls, 0);
    });

    test('a failing hasher leaves rows NULL and adds still work', () async {
      Future<List<String?>> brokenForWardrobe(List<String> paths) async {
        if (paths.any((path) => p.isWithin(storage.wardrobeRoot, path))) {
          throw StateError('isolate died');
        }
        return hashFiles(paths);
      }

      await insertRow('old');
      await writeOriginal('old', 'old photo');
      final broken = WardrobeRepository(
        db,
        storage,
        hashFiles: brokenForWardrobe,
      );

      await expectLater(broken.backfillPhotoHashes(), completes);
      final saved = await broken.addFromStaged(
        await stage('p1'),
        type: GarmentType.tShirt,
      );

      expect(
        await broken.isDuplicate(await stage('p2', photo: 'p1/original.jpg')),
        isTrue,
      );
      expect(
        await broken.isDuplicate(await stage('p3', photo: 'old photo')),
        isFalse,
        reason: 'an unhashed row cannot be matched',
      );
      expect(await storedHashes(), {
        'old': null,
        saved.id: hashOf('p1/original.jpg'),
      });
    });

    test('a backfilled piece is matched by isDuplicate and the save', () async {
      await insertRow('old');
      await writeOriginal('old', 'old photo');
      final staged = await stage('p1', photo: 'old photo');

      expect(await repo.isDuplicate(staged), isTrue);
      await expectLater(
        repo.addFromStaged(staged, type: GarmentType.casualDress),
        throwsA(isA<DuplicatePieceException>()),
      );
      expect(await storedHashes(), {'old': hashOf('old photo')});
    });
  });

  group('analysis', () {
    PieceAnalysis measured(int l) => PieceAnalysis(
      colors: [MeasuredColor(l: l, a: 0, b: 0, share: 10000)],
      edge: 0,
      strong: 0,
      fragmentation: 0,
      aspect: 100,
      twoRun: 0,
      legs: 0,
      p3: false,
    );
    const older = analysisVersion - 1;

    Future<Map<String, (PieceAnalysis?, int?)>> storedAnalyses() async => {
      for (final row in await db.select(db.clothingItems).get())
        row.id: (row.analysis, row.analysisVersion),
    };

    Future<void> setAnalysis(
      String id,
      PieceAnalysis? analysis,
      int? version,
    ) => (db.update(db.clothingItems)..where((t) => t.id.equals(id))).write(
      ClothingItemsCompanion(
        analysis: Value(analysis),
        analysisVersion: Value(version),
      ),
    );

    String display(String id) =>
        p.join(storage.itemDir(id), PieceFiles.display);

    test('a save stores the cutout\'s analysis, or none if it fails', () async {
      final analyzed = <String>[];
      for (final (id, analyze, stored)
          in <(String, PieceAnalyzer, (PieceAnalysis?, int?))>[
            (
              'ok',
              (paths) async {
                analyzed.addAll(paths);
                return [measured(1)];
              },
              (measured(1), analysisVersion),
            ),
            ('none', (_) async => [null], (null, null)),
            ('throws', (_) => throw StateError('isolate died'), (null, null)),
          ]) {
        final item = await WardrobeRepository(
          db,
          storage,
          analyze: analyze,
        ).addFromStaged(await stage(id), type: GarmentType.tShirt);

        expect((item.analysis, item.analysisVersion), stored, reason: id);
        expect(await repo.getItem(id), item, reason: id);
      }
      expect(analyzed, [p.join(storage.stagingDir('ok'), PieceFiles.display)]);
    });

    test(
      'analyzePieces fills missing and older analyses in id order',
      () async {
        for (final id in ['old', 'missing', 'current', 'failing']) {
          await insertRow(id);
        }
        await setAnalysis('old', measured(1), older);
        await setAnalysis('current', measured(2), analysisVersion);
        await setAnalysis('failing', measured(3), older);
        final calls = <List<String>>[];
        final analyzing = WardrobeRepository(
          db,
          storage,
          analyze: (paths) async {
            calls.add(paths);
            return [null, measured(9), measured(9)];
          },
        );

        await analyzing.analyzePieces();

        expect(calls, [
          [display('failing'), display('missing'), display('old')],
        ]);
        expect(await storedAnalyses(), {
          'current': (measured(2), analysisVersion),
          'failing': (measured(3), older),
          'missing': (measured(9), analysisVersion),
          'old': (measured(9), analysisVersion),
        });
      },
    );

    test('analyzePieces writes in one transaction and never throws', () async {
      await insertRow('a');
      await insertRow('b');
      await db.customStatement(
        "CREATE TRIGGER t BEFORE UPDATE ON clothing_items WHEN NEW.id = 'b' BEGIN SELECT RAISE(ABORT,'full'); END",
      );

      await expectLater(
        WardrobeRepository(
          db,
          storage,
          analyze: (_) async => [measured(1), measured(2)],
        ).analyzePieces(),
        completes,
      );
      await expectLater(
        WardrobeRepository(
          db,
          storage,
          analyze: (_) => throw StateError('isolate died'),
        ).analyzePieces(),
        completes,
      );

      expect(await storedAnalyses(), {'a': (null, null), 'b': (null, null)});
    });

    test('a type set or a piece analyzed meanwhile survives', () async {
      await insertRow('typed');
      await insertRow('fresh');
      final analyzing = WardrobeRepository(
        db,
        storage,
        analyze: (paths) async {
          // A type change while the isolate runs.
          await repo.updateType('typed', GarmentType.jeans);
          await setAnalysis('fresh', measured(2), analysisVersion);
          return [measured(9), measured(9)];
        },
      );

      await analyzing.analyzePieces();

      expect((await repo.getItem('typed'))!.type, GarmentType.jeans);
      expect(await storedAnalyses(), {
        'fresh': (measured(2), analysisVersion),
        'typed': (measured(9), analysisVersion),
      });
    });

    test('a type change keeps the analysis and the photo hash', () async {
      await insertRow('a', hash: 'h');
      await setAnalysis('a', measured(5), analysisVersion);

      await repo.updateType('a', GarmentType.jeans);

      expect(await storedAnalyses(), {'a': (measured(5), analysisVersion)});
      expect(await storedHashes(), {'a': 'h'});
    });

    test('analyzePieces runs once per repository, only when needed', () async {
      var calls = 0;
      Future<List<PieceAnalysis?>> counting(List<String> paths) async {
        calls++;
        return List.filled(paths.length, null);
      }

      await WardrobeRepository(db, storage, analyze: counting).analyzePieces();
      expect(calls, 0, reason: 'nothing to analyze');
      await insertRow('a');
      final first = WardrobeRepository(db, storage, analyze: counting);
      await first.analyzePieces();
      await first.analyzePieces();
      expect(calls, 1);

      await WardrobeRepository(db, storage, analyze: counting).analyzePieces();
      expect(calls, 2, reason: 'a new app run retries an unanalyzed piece');
    });
  });
}

class _HookedRepository extends WardrobeRepository {
  _HookedRepository(super.db, super.storage, {required this.beforeInsert});

  final Future<void> Function(ClothingItem item) beforeInsert;

  @override
  Future<void> insertPiece(ClothingItem item, String photoHash) async {
    await beforeInsert(item);
    return super.insertPiece(item, photoHash);
  }
}
