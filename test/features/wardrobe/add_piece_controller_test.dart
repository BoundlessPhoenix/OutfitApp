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

  test("starts empty and can't save, even with a type", () {
    final fresh = Object();
    final empty = container.listen(addPieceProvider(fresh), (_, _) {});
    addTearDown(empty.close);
    final other = container.read(addPieceProvider(fresh).notifier);
    expect(empty.read().phase, AddPiecePhase.empty);
    expect(empty.read().staged, isNull);

    other.selectType(GarmentType.polo);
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
    expect(state().canSave, isFalse, reason: 'no type yet');
    controller().selectType(GarmentType.polo);
    expect(state().canSave, isTrue);
  });

  test('a new category clears the type; the same one keeps it', () async {
    runner.finish(CutoutStatus.ok);
    await pumpEventQueue();
    controller().selectType(GarmentType.polo);

    controller().selectCategory(ClothingCategory.top);
    expect(state().type, GarmentType.polo);
    controller().selectCategory(ClothingCategory.bottom);
    expect(state().category, ClothingCategory.bottom);
    expect(state().type, isNull);
    expect(state().canSave, isFalse);
  });

  test('a failed cutout and a crash are failed and unreadable', () async {
    runner.finish(CutoutStatus.lowContrast);
    await pumpEventQueue();
    expect(state().phase, AddPiecePhase.failed);
    controller().selectType(GarmentType.polo);
    expect(state().canSave, isFalse);

    controller().usePhoto(const PickedPhoto('photos/again.jpg'));
    runner.crash();
    await pumpEventQueue();
    expect(state().phase, AddPiecePhase.unreadable);
    expect(state().type, GarmentType.polo, reason: 'kept on retake');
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

  test('save adds the piece with its type and keeps its files', () async {
    runner.finish(CutoutStatus.ok);
    await pumpEventQueue();
    controller().selectType(GarmentType.workDress);

    expect(await controller().save(), isTrue);
    expect(state().phase, AddPiecePhase.saved);
    final items = await repository.watchItems().first;
    expect(items.single.id, 'staged-1');
    expect(items.single.category, ClothingCategory.dress);
    expect(items.single.type, GarmentType.workDress);

    sub.close();
    container.dispose();
    expect(runner.discarded, isEmpty);
  });

  Future<void> readyAsTop() async {
    runner.finish(CutoutStatus.ok);
    await pumpEventQueue();
    controller().selectType(GarmentType.tShirt);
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

  group('a photo already in the wardrobe', () {
    setUp(() async {
      await repository.seed([testItem('a', ClothingCategory.top)]);
      repository.photoOf['staged-1'] = 'photo-a';
    });

    Future<List<String>> ids() async =>
        (await db.select(db.clothingItems).get()).map((i) => i.id).toList();

    test('is a duplicate after the spinner; Save stays off', () async {
      repository.hasher.hold = Completer<void>();
      runner.finish(CutoutStatus.ok);
      await pumpEventQueue();
      expect(state().phase, AddPiecePhase.processing, reason: 'checking');

      repository.hasher.hold!.complete();
      await pumpEventQueue();
      expect(state().phase, AddPiecePhase.duplicate);
      expect(state().staged?.id, 'staged-1');
      controller().selectType(GarmentType.workDress);
      expect(state().phase, AddPiecePhase.duplicate);
      expect(state().canSave, isFalse);
      expect(await controller().save(), isFalse);
      expect(runner.discarded, isEmpty);
      expect(await ids(), ['a']);
    });

    test('a retake replaces it and leaving discards it', () async {
      runner.finish(CutoutStatus.ok);
      await pumpEventQueue();
      expect(state().phase, AddPiecePhase.duplicate);

      controller().usePhoto(const PickedPhoto('photos/other.jpg'));
      expect(runner.discarded.map((s) => s.id), ['staged-1']);
      runner.finish(CutoutStatus.ok);
      await pumpEventQueue();
      expect(state().phase, AddPiecePhase.ready);
      expect(state().staged?.id, 'staged-2');

      repository.photoOf['staged-3'] = 'photo-a';
      controller().usePhoto(const PickedPhoto('photos/again.jpg'));
      runner.finish(CutoutStatus.ok);
      await pumpEventQueue();
      expect(state().phase, AddPiecePhase.duplicate);
      sub.close();
      await pumpEventQueue();
      expect(runner.discarded.map((s) => s.id), [
        'staged-1',
        'staged-2',
        'staged-3',
      ]);
    });

    test('a check that ends after a retake is ignored', () async {
      final first = Completer<void>();
      repository.hasher.hold = first;
      runner.finish(CutoutStatus.ok);
      await pumpEventQueue();
      controller().usePhoto(const PickedPhoto('photos/other.jpg'));
      expect(runner.discarded.map((s) => s.id), ['staged-1']);

      repository.hasher.hold = null;
      runner.finish(CutoutStatus.ok);
      await pumpEventQueue();
      expect(state().phase, AddPiecePhase.ready);
      expect(state().staged?.id, 'staged-2');

      first.complete();
      await pumpEventQueue();
      expect(state().phase, AddPiecePhase.ready, reason: 'stale duplicate');
      expect(state().staged?.id, 'staged-2');
    });

    test('leaving during the check discards the staged files', () async {
      repository.hasher.hold = Completer<void>();
      runner.finish(CutoutStatus.ok);
      await pumpEventQueue();
      sub.close();
      await pumpEventQueue();
      expect(runner.discarded.map((s) => s.id), ['staged-1']);
      repository.hasher.hold!.complete();
      await pumpEventQueue();
      expect(runner.discarded.map((s) => s.id), ['staged-1']);
    });

    test('a check that fails lets the photo through', () async {
      repository.hasher.failWith = Exception('locked');
      runner.finish(CutoutStatus.ok);
      await pumpEventQueue();
      expect(state().phase, AddPiecePhase.ready);
    });

    test('a failed cutout is never checked', () async {
      repository.hasher.hold = Completer<void>();
      runner.finish(CutoutStatus.noItem);
      await pumpEventQueue();
      expect(state().phase, AddPiecePhase.failed);
    });
  });

  group('a duplicate found at save', () {
    Future<void> raceToSave() async {
      await readyAsTop();
      expect(state().phase, AddPiecePhase.ready);
      await repository.seed([testItem('b', ClothingCategory.shoes)]);
      repository.photoOf['staged-1'] = 'photo-b';
    }

    test('keeps the intact files and shows the duplicate', () async {
      await raceToSave();
      expect(await controller().save(), isFalse);
      expect(state().phase, AddPiecePhase.duplicate);
      expect(state().staged?.id, 'staged-1');
      expect(state().canSave, isFalse);
      expect(runner.discarded, isEmpty);
      expect(repository.added, isEmpty);
      expect((await db.select(db.clothingItems).get()).single.id, 'b');

      sub.close();
      await pumpEventQueue();
      expect(runner.discarded.map((s) => s.id), ['staged-1']);
    });

    test('discards lost files and still shows the duplicate', () async {
      await raceToSave();
      runner.filesIntact = false;
      expect(await controller().save(), isFalse);
      expect(state().phase, AddPiecePhase.duplicate);
      expect(state().staged, isNull);
      expect(runner.discarded.map((s) => s.id), ['staged-1']);
    });

    test('leaving while lost files are discarded sets no state', () async {
      await raceToSave();
      runner
        ..filesIntact = false
        ..holdDiscard = Completer<void>();
      final saving = controller().save();
      await pumpEventQueue();
      expect(runner.discarded.map((s) => s.id), ['staged-1']);
      sub.close();
      await pumpEventQueue();

      runner.holdDiscard!.complete();
      expect(await saving, isFalse);
      expect(runner.discarded.map((s) => s.id), ['staged-1']);
    });

    test('after leaving, discards the intact files', () async {
      await raceToSave();
      repository.holdAdd = Completer<void>();
      final saving = controller().save();
      await pumpEventQueue();
      sub.close();
      await pumpEventQueue();
      expect(runner.discarded, isEmpty);

      repository.holdAdd!.complete();
      expect(await saving, isFalse);
      expect(runner.discarded.map((s) => s.id), ['staged-1']);
    });
  });

  test(
    'a different photo saves, and a deleted piece can be added again',
    () async {
      await repository.seed([testItem('a', ClothingCategory.top)]);
      await readyAsTop();
      expect(await controller().save(), isTrue);

      final again = Object();
      final next = container.listen(addPieceProvider(again), (_, _) {});
      addTearDown(next.close);
      final other = container.read(addPieceProvider(again).notifier);
      repository.photoOf['staged-2'] = 'photo-a';
      other.usePhoto(const PickedPhoto('photos/a.jpg'));
      runner.finish(CutoutStatus.ok);
      await pumpEventQueue();
      expect(next.read().phase, AddPiecePhase.duplicate);

      await repository.deleteItem('a');
      repository.photoOf['staged-3'] = 'photo-a';
      other.usePhoto(const PickedPhoto('photos/a.jpg'));
      runner.finish(CutoutStatus.ok);
      await pumpEventQueue();
      expect(next.read().phase, AddPiecePhase.ready);
      other.selectType(GarmentType.tShirt);
      expect(await other.save(), isTrue);
      expect(
        (await db.select(db.clothingItems).get()).map((i) => i.id).toSet(),
        {'staged-1', 'staged-3'},
      );
    },
  );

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
