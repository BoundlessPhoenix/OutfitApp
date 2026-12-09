import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/imaging/cutout_status.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_controller.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_screen.dart';
import 'package:outfit_app/platform/photo_source.dart';
import 'package:outfit_engine/outfit_engine.dart';

import '../../helpers/test_app.dart';

void main() {
  const photo = PickedPhoto('photos/shirt.jpg');
  final session = Object();
  late AppDatabase db;
  late FakeWardrobeRepository repository;
  late FakeCutoutRunner runner;
  late ProviderContainer container;
  late ProviderSubscription<AddPieceState> sub;

  AddPieceState state() => container.read(addPieceProvider(session));
  AddPieceController controller() =>
      container.read(addPieceProvider(session).notifier);

  setUp(() {
    db = openTestDatabase();
    repository = FakeWardrobeRepository(db);
    runner = FakeCutoutRunner(autoStatus: null);
    container = ProviderContainer(
      overrides: [
        wardrobeRepositoryProvider.overrideWithValue(repository),
        cutoutRunnerProvider.overrideWithValue(runner),
      ],
    );
    sub = container.listen(addPieceProvider(session), (_, _) {});
    controller().usePhoto(photo);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test("starts empty and can't save, even with a category", () {
    final fresh = Object();
    final empty = container.listen(addPieceProvider(fresh), (_, _) {});
    addTearDown(empty.close);
    final other = container.read(addPieceProvider(fresh).notifier);
    expect(empty.read().phase, AddPiecePhase.empty);
    expect(empty.read().staged, isNull);

    other.selectCategory(ClothingCategory.top);
    expect(empty.read().category, ClothingCategory.top);
    expect(empty.read().canSave, isFalse);
    expect(runner.sources, [photo.path], reason: 'only the main session');
  });

  test('processes the photo, then is ready with the cutout', () async {
    expect(state().phase, AddPiecePhase.processing);
    expect(runner.sources, [photo.path]);

    runner.finish(CutoutStatus.ok);
    await pumpEventQueue();
    expect(state().phase, AddPiecePhase.ready);
    expect(state().staged?.previewPath, 'staging/staged-1/display.png');
    expect(state().canSave, isFalse, reason: 'no category yet');

    controller().selectCategory(ClothingCategory.top);
    expect(state().canSave, isTrue);
  });

  test('a failed cutout and a crash are failed and unreadable', () async {
    runner.finish(CutoutStatus.lowContrast);
    await pumpEventQueue();
    expect(state().phase, AddPiecePhase.failed);
    controller().selectCategory(ClothingCategory.top);
    expect(state().canSave, isFalse);

    controller().usePhoto(const PickedPhoto('photos/again.jpg'));
    runner.crash();
    await pumpEventQueue();
    expect(state().phase, AddPiecePhase.unreadable);
    expect(state().category, ClothingCategory.top, reason: 'kept on retake');
  });

  test(
    'retake discards the old files and ignores a late earlier run',
    () async {
      controller().usePhoto(const PickedPhoto('photos/again.jpg'));
      expect(runner.pending, 2);

      runner.finish(CutoutStatus.ok);
      await pumpEventQueue();
      expect(state().phase, AddPiecePhase.processing, reason: 'stale run');
      expect(runner.discarded.map((s) => s.id), ['staged-1']);

      runner.finish(CutoutStatus.ok);
      await pumpEventQueue();
      expect(state().staged?.id, 'staged-2');

      controller().usePhoto(const PickedPhoto('photos/third.jpg'));
      expect(runner.discarded.map((s) => s.id), ['staged-1', 'staged-2']);
    },
  );

  test('save adds the piece and keeps its files', () async {
    runner.finish(CutoutStatus.ok);
    await pumpEventQueue();
    controller().selectCategory(ClothingCategory.dress);

    expect(await controller().save(), isTrue);
    expect(state().phase, AddPiecePhase.saved);
    final items = await repository.watchItems().first;
    expect(items.single.id, 'staged-1');
    expect(items.single.category, ClothingCategory.dress);

    sub.close();
    container.dispose();
    expect(runner.discarded, isEmpty);
  });

  Future<void> readyAsTop() async {
    runner.finish(CutoutStatus.ok);
    await pumpEventQueue();
    controller().selectCategory(ClothingCategory.top);
  }

  test('a failed save keeps the files and lets Save try again', () async {
    await readyAsTop();
    repository.failWith = Exception('disk full');

    expect(await controller().save(), isFalse);
    expect(state().phase, AddPiecePhase.saveFailed);
    expect(state().canSave, isTrue);
    expect(runner.discarded, isEmpty);

    repository.failWith = null;
    expect(await controller().save(), isTrue);
    expect(state().phase, AddPiecePhase.saved);
  });

  test('a failed save that lost the files offers only a new photo', () async {
    await readyAsTop();
    repository.failWith = Exception('disk full');
    runner.filesIntact = false;

    expect(await controller().save(), isFalse);
    expect(state().phase, AddPiecePhase.saveLost);
    expect(state().staged, isNull);
    expect(state().canSave, isFalse);
    expect(runner.discarded.map((s) => s.id), ['staged-1']);

    controller().usePhoto(const PickedPhoto('photos/again.jpg'));
    runner.finish(CutoutStatus.ok);
    await pumpEventQueue();
    expect(state().canSave, isTrue, reason: 'category kept');
  });

  test('leaving mid-save never discards the folder being moved', () async {
    await readyAsTop();
    repository.holdAdd = Completer<void>();
    final saving = controller().save();
    await pumpEventQueue();

    sub.close();
    await pumpEventQueue();
    expect(runner.discarded, isEmpty);

    repository.holdAdd!.complete();
    expect(await saving, isTrue);
    expect(runner.discarded, isEmpty);
    expect((await repository.watchItems().first).single.id, 'staged-1');
  });

  test('leaving without saving discards the staged files', () async {
    runner.finish(CutoutStatus.ok);
    await pumpEventQueue();
    sub.close();
    await pumpEventQueue();
    expect(runner.discarded.map((s) => s.id), ['staged-1']);
  });

  test('a run that finishes after leaving is discarded too', () async {
    sub.close();
    await pumpEventQueue();
    runner.finish(CutoutStatus.ok);
    await pumpEventQueue();
    expect(runner.discarded.map((s) => s.id), ['staged-1']);
  });

  test('every failure has its own tip, and no tip once it works', () {
    expect(cutoutTip(CutoutStatus.ok), isNull);
    final tips = {
      for (final s in CutoutStatus.values)
        if (s != CutoutStatus.ok) s: cutoutTip(s),
    };
    expect(tips.values, everyElement(isNotNull));
    expect(tips.values.toSet(), hasLength(tips.length));
    expect(tips[CutoutStatus.noItem], contains('Move closer'));
  });
}
