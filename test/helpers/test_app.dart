import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:outfit_app/app/app.dart';
import 'package:outfit_app/app/shell/floating_tab_bar.dart';
import 'package:outfit_app/app/widgets/cutout_image.dart';
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/imaging/cutout_status.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/data/settings_repository.dart';
import 'package:outfit_app/data/storage/app_storage.dart';
import 'package:outfit_app/data/storage/cutout_runner.dart';
import 'package:outfit_app/data/storage/staged_piece.dart';
import 'package:outfit_app/data/wardrobe_repository.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/platform/photo_source.dart';
import 'package:outfit_engine/outfit_engine.dart';
import 'package:path/path.dart' as p;

/// The fakes behind a pumped app, for tests to drive and inspect.
class TestApp {
  TestApp({
    required this.db,
    required this.repository,
    required this.runner,
    required this.photos,
  });

  final AppDatabase db;
  final FakeWardrobeRepository repository;
  final FakeCutoutRunner runner;
  final FakePhotoSource photos;

  /// One-shot read; a stream's first value waits on a timer fake async never fires.
  Future<List<ClothingItem>> items() async =>
      (await db.select(db.clothingItems).get())..sort(compareClothingItems);
}

/// Pumps the whole app on an in-memory database, with no files, camera or isolates.
Future<TestApp> pumpTestApp(
  WidgetTester tester, {
  List<ClothingItem> items = const [],
  FakePhotoSource? photos,
  FakeCutoutRunner? runner,
  Size? size,
  int? outfitSeed,
  int? outfitIndex,
}) async {
  if (size != null) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  final db = openTestDatabase();
  final repository = FakeWardrobeRepository(db);
  await repository.seed(items);
  await saveOutfitPosition(db, seed: outfitSeed, index: outfitIndex);
  final app = TestApp(
    db: db,
    repository: repository,
    runner: runner ?? FakeCutoutRunner(),
    photos: photos ?? FakePhotoSource(),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...testOverrides(db, repository: repository),
        cutoutRunnerProvider.overrideWithValue(app.runner),
        photoSourceProvider.overrideWithValue(app.photos),
      ],
      child: const OutfitApp(),
    ),
  );
  await tester.pumpAndSettle();
  addTearDown(() async {
    // Unmount first so no stream is still listening when the database closes.
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
  return app;
}

Finder tabBarItem(String label) => find.descendant(
  of: find.byType(FloatingTabBar),
  matching: find.text(label),
);

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(tabBarItem(label));
  await tester.pumpAndSettle();
}

/// The database, repository and picture fakes, for pumping a single screen.
List<Override> testOverrides(
  AppDatabase db, {
  FakeWardrobeRepository? repository,
}) => [
  appStorageProvider.overrideWithValue(FakeWardrobeRepository.storage),
  appDatabaseProvider.overrideWithValue(db),
  wardrobeRepositoryProvider.overrideWithValue(
    repository ?? FakeWardrobeRepository(db),
  ),
  pieceImageProvider.overrideWithValue(FakePieceImage.new),
];

/// Stores the outfit seed and position as if an earlier run had saved them.
Future<void> saveOutfitPosition(AppDatabase db, {int? seed, int? index}) async {
  for (final (key, value) in [
    (SettingsRepository.outfitSeedKey, seed),
    (SettingsRepository.outfitIndexKey, index),
  ]) {
    if (value == null) continue;
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: '$value'),
        );
  }
}

/// An empty in-memory database whose streams close with it.
AppDatabase openTestDatabase() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

/// A saved piece with fake paths; [minute] orders pieces by creation time.
ClothingItem testItem(String id, ClothingCategory category, {int minute = 0}) {
  final at = DateTime.utc(2026, 12, 1, 9, minute);
  return ClothingItem(
    id: id,
    category: category,
    imagePath: 'wardrobe/$id/display.png',
    thumbnailPath: 'wardrobe/$id/thumb.png',
    originalPath: 'wardrobe/$id/original.jpg',
    createdAt: at,
    updatedAt: at,
  );
}

/// Hashes a path to `photo-<folder id>` unless [photoOf] says otherwise; no isolate.
class FakeFileHasher {
  /// Photo hash by piece or staged id.
  final photoOf = <String, String>{};

  /// When set, hashing waits for it.
  Completer<void>? hold;

  /// When set, hashing throws it.
  Exception? failWith;

  Future<List<String?>> call(List<String> absolutePaths) async {
    await hold?.future;
    if (failWith case final error?) throw error;
    return [
      for (final id in absolutePaths.map((path) => p.basename(p.dirname(path))))
        photoOf[id] ?? 'photo-$id',
    ];
  }
}

/// The real repository's queries and duplicate check over the test database; adds and deletes skip the files.
class FakeWardrobeRepository extends WardrobeRepository {
  FakeWardrobeRepository(AppDatabase db) : this._(db, FakeFileHasher());

  FakeWardrobeRepository._(this.db, this.hasher)
    : super(db, storage, clock: _tick, hashFiles: hasher.call);

  final AppDatabase db;
  final FakeFileHasher hasher;
  final added = <StagedPiece>[];
  final deleted = <String>[];

  /// Photo hash by id, read when seeding and hashing; other ids get `photo-<id>`.
  Map<String, String> get photoOf => hasher.photoOf;

  /// When set, adds, updates and deletes throw it, as a full disk would.
  Exception? failWith;

  /// When set, adds wait for it, so a test can act mid-save.
  Completer<void>? holdAdd;

  /// Never touched: no fake path is ever read from disk.
  static final storage = AppStorage('unused-test-root');

  static var _minute = 0;
  static DateTime _tick() =>
      DateTime.utc(2026, 12, 2).add(Duration(minutes: _minute++));

  Future<void> seed(List<ClothingItem> items) async {
    for (final item in items) {
      await _insert(item);
    }
  }

  @override
  Future<ClothingItem> addFromStaged(
    StagedPiece staged, {
    required ClothingCategory category,
  }) async {
    await holdAdd?.future;
    if (failWith case final error?) throw error;
    final hash = await photoHashOf(staged);
    if (hash == null) throw StateError('No original for ${staged.id}');
    final now = _tick();
    final item = testItem(
      staged.id,
      category,
    ).copyWith(createdAt: now, updatedAt: now);
    await insertPiece(item, hash);
    added.add(staged);
    return item;
  }

  @override
  Future<void> deleteItem(String id) async {
    if (failWith case final error?) throw error;
    deleted.add(id);
    await deletePieceRows(id);
  }

  @override
  Future<ClothingItem?> updateItem(
    String id, {
    required ClothingCategory category,
  }) async {
    if (failWith case final error?) throw error;
    return super.updateItem(id, category: category);
  }

  Future<void> _insert(ClothingItem item) => db
      .into(db.clothingItems)
      .insert(
        ClothingItemsCompanion.insert(
          id: item.id,
          category: item.category,
          imagePath: item.imagePath,
          thumbnailPath: item.thumbnailPath,
          originalPath: item.originalPath,
          createdAt: item.createdAt,
          updatedAt: item.updatedAt,
          photoHash: Value(photoOf[item.id] ?? 'photo-${item.id}'),
        ),
      );
}

/// Stages instantly with [autoStatus], or holds each run until [finish] when it's null.
class FakeCutoutRunner implements CutoutRunner {
  FakeCutoutRunner({this.autoStatus = CutoutStatus.ok});

  CutoutStatus? autoStatus;
  final sources = <String>[];
  final discarded = <StagedPiece>[];
  final _pending = <(String, Completer<StagedPiece>)>[];
  var _count = 0;

  int get pending => _pending.length;

  @override
  Future<StagedPiece> stage(String sourcePath) {
    sources.add(sourcePath);
    final completer = Completer<StagedPiece>();
    _pending.add(('staged-${++_count}', completer));
    final status = autoStatus;
    if (status != null) finish(status);
    return completer.future;
  }

  /// Completes the oldest held run.
  void finish(CutoutStatus status) {
    final (id, completer) = _pending.removeAt(0);
    completer.complete(stagedPiece(id, status));
  }

  /// Fails the oldest held run, as an isolate crash would.
  void crash() => _pending.removeAt(0).$2.completeError(StateError('crash'));

  static StagedPiece stagedPiece(String id, CutoutStatus status) => StagedPiece(
    id: id,
    status: status,
    previewPath: switch (status) {
      CutoutStatus.ok => 'staging/$id/display.png',
      CutoutStatus.unreadable => null,
      _ => 'staging/$id/original.jpg',
    },
  );

  /// When set, discards wait for it once recorded.
  Completer<void>? holdDiscard;

  @override
  Future<void> discard(StagedPiece staged) async {
    discarded.add(staged);
    await holdDiscard?.future;
  }

  /// What [hasFiles] reports, as if the files were checked on disk.
  bool filesIntact = true;

  @override
  Future<bool> hasFiles(StagedPiece staged) async => filesIntact;
}

/// Hands out queued photos; an empty queue means the user cancelled.
class FakePhotoSource implements PhotoSource {
  FakePhotoSource({this.canTakePhoto = true, this.cameraDenied = false});

  @override
  bool canTakePhoto;
  bool cameraDenied;
  final taken = <PickedPhoto>[];
  final chosen = <PickedPhoto>[];
  var takeCalls = 0;
  var chooseCalls = 0;

  /// When set, the picker stays open until it completes.
  Completer<void>? hold;

  @override
  Future<PickedPhoto?> take() async {
    takeCalls++;
    await hold?.future;
    if (cameraDenied) throw const CameraAccessDenied();
    return taken.isEmpty ? null : taken.removeAt(0);
  }

  @override
  Future<PickedPhoto?> choose() async {
    chooseCalls++;
    await hold?.future;
    return chosen.isEmpty ? null : chosen.removeAt(0);
  }
}

/// A tiny in-memory PNG that remembers which stored path it stands for.
class FakePieceImage extends MemoryImage {
  FakePieceImage(this.path)
    : super(
        brokenPaths.contains(path)
            ? _broken
            : tallPaths.contains(path)
            ? _tall
            : _png,
      );

  final String path;

  /// Paths that decode to a tall, narrow picture, like a long dress.
  static final tallPaths = <String>{};

  /// Paths whose bytes fail to decode, as a missing or corrupt file would.
  static final brokenPaths = <String>{};

  static final Uint8List _broken = Uint8List.fromList([0, 1, 2, 3]);

  static final Uint8List _png = img.encodePng(
    img.Image(width: 2, height: 2, numChannels: 4),
  );
  static final Uint8List _tall = img.encodePng(
    img.Image(width: 40, height: 400, numChannels: 4),
  );

  @override
  bool operator ==(Object other) =>
      other is FakePieceImage && other.path == path;

  @override
  int get hashCode => path.hashCode;
}

/// Pictures on screen of the stored [path]; a cutout and its halo count once.
Finder findPieceImage(String path) => find.byElementPredicate((element) {
  bool shows(ImageProvider<Object> image) => switch (image) {
    ResizeImage(:final imageProvider) => shows(imageProvider),
    FakePieceImage(path: final shown) => shown == path,
    _ => false,
  };
  return switch (element.widget) {
    CutoutImage(:final image) => shows(image),
    Image(:final image) =>
      shows(image) &&
          element.findAncestorWidgetOfExactType<CutoutImage>() == null,
    _ => false,
  };
});
