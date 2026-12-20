import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/app_brightness.dart';
import 'package:outfit_app/app/shell/floating_tab_bar.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_button.dart';
import 'package:outfit_app/data/imaging/cutout_status.dart';
import 'package:outfit_app/data/storage/staged_piece.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_actions.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_controller.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_screen.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';
import 'package:outfit_app/features/wardrobe/wardrobe_screen.dart';
import 'package:outfit_app/platform/photo_source.dart';
import 'package:outfit_engine/outfit_engine.dart';

import '../../helpers/test_app.dart';

const _phone = Size(393, 852);
const _shirt = PickedPhoto('photos/shirt.jpg');

Future<void> tapAddAPiece(WidgetTester tester) async {
  final button = find.text('Add a Piece').first;
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

AppButton saveButton(WidgetTester tester) =>
    tester.widget<AppButton>(find.widgetWithText(AppButton, 'Save'));

/// The line under Save; null when it's blank.
String? hint(WidgetTester tester) {
  final text = tester.widget<Text>(
    find
        .descendant(
          of: find.byWidgetPredicate(
            (w) => w is Column && w.children.whereType<AppButton>().isNotEmpty,
          ),
          matching: find.byType(Text),
        )
        .last,
  );
  return text.data!.isEmpty ? null : text.data;
}

/// Scrolls [label] into view and taps it; choosing a category scrolls the page.
Future<void> tapText(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

/// Taps [type]'s category tile, then its chip.
Future<void> chooseType(WidgetTester tester, GarmentType type) async {
  await tapText(tester, type.category.label);
  await tapText(tester, type.label);
}

/// Wardrobe, Add a Piece, then Choose Photo with a photo queued.
Future<TestApp> openNewPiece(
  WidgetTester tester, {
  FakeCutoutRunner? runner,
  bool canTakePhoto = true,
  List<ClothingItem> items = const [],
  Map<String, String> photoOf = const {},
}) async {
  final photos = FakePhotoSource(canTakePhoto: canTakePhoto)
    ..chosen.add(_shirt);
  final app = await pumpTestApp(
    tester,
    size: _phone,
    photos: photos,
    runner: runner,
    items: items,
  );
  app.repository.photoOf.addAll(photoOf);
  await openTab(tester, 'Wardrobe');
  await tapAddAPiece(tester);
  await tester.ensureVisible(find.text('Choose Photo'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Choose Photo'));
  // A held run spins forever, so settle by time instead.
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (app.runner.pending == 0) await tester.pumpAndSettle();
  return app;
}

void main() {
  setUp(() => OutfitDeck.nudged = true);

  testWidgets('Add a Piece opens New Piece straight away, ready for a photo', (
    tester,
  ) async {
    final app = await pumpTestApp(tester, size: _phone);
    await openTab(tester, 'Wardrobe');
    expect(find.text('Your Wardrobe Is Empty'), findsOneWidget);

    await tapAddAPiece(tester);
    expect(find.byType(AddPieceScreen), findsOneWidget);
    expect(find.text(backgroundTip), findsOneWidget);
    expect(find.text('Take Photo'), findsOneWidget);
    expect(find.text('Choose Photo'), findsOneWidget);
    expect(find.text('Retake'), findsNothing);
    expect(find.text('Accessory').hitTestable(), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);
    expect(app.runner.sources, isEmpty);
    expect(app.photos.takeCalls + app.photos.chooseCalls, 0);
  });

  testWidgets('without a camera New Piece offers only Choose Photo', (
    tester,
  ) async {
    await pumpTestApp(
      tester,
      size: _phone,
      photos: FakePhotoSource(canTakePhoto: false),
    );
    await openTab(tester, 'Wardrobe');
    await tapAddAPiece(tester);
    expect(find.text('Take Photo'), findsNothing);
    expect(find.text('Choose Photo'), findsOneWidget);
  });

  testWidgets('cancelling the picker stays on New Piece; Cancel goes back', (
    tester,
  ) async {
    final app = await pumpTestApp(tester, size: _phone);
    await openTab(tester, 'Wardrobe');
    await tapAddAPiece(tester);
    await tester.tap(find.text('Take Photo'));
    await tester.pumpAndSettle();

    expect(app.photos.takeCalls, 1);
    expect(find.byType(AddPieceScreen), findsOneWidget);
    expect(find.text(backgroundTip), findsOneWidget);
    expect(app.runner.sources, isEmpty);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AddPieceScreen), findsNothing);
    expect(find.byType(WardrobeScreen).hitTestable(), findsOneWidget);
    expect(app.runner.discarded, isEmpty);
  });

  testWidgets('Save needs both a good cutout and a type', (tester) async {
    final photos = FakePhotoSource()..chosen.add(_shirt);
    await pumpTestApp(tester, size: _phone, photos: photos);
    await openTab(tester, 'Wardrobe');
    await tapAddAPiece(tester);

    await chooseType(tester, GarmentType.workDress);
    expect(saveButton(tester).onPressed, isNull, reason: 'no photo yet');

    await tapText(tester, 'Choose Photo');
    expect(find.text(backgroundTip), findsNothing);
    expect(find.text('Choose Another'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNotNull, reason: 'type kept');
  });

  testWidgets('a category shows its types in order, in view, none chosen', (
    tester,
  ) async {
    await openNewPiece(tester);
    expect(find.text('Type'), findsNothing);

    await tester.tap(find.text('Bottoms'));
    await tester.pumpAndSettle();
    final chips = find.descendant(
      of: find.byType(Wrap),
      matching: find.byType(Text),
    );
    expect(tester.widgetList<Text>(chips).map((t) => t.data), [
      for (final type in GarmentType.of(ClothingCategory.bottom)) type.label,
    ]);
    expect(find.text('Other').hitTestable(), findsOneWidget, reason: 'in view');
    expect(
      tester.getSemantics(find.bySemanticsLabel('Jeans')),
      isSemantics(
        isButton: true,
        isInMutuallyExclusiveGroup: true,
        hasSelectedState: true,
        isSelected: false,
      ),
    );
    expect(hint(tester), 'Choose a type.');

    await chooseType(tester, GarmentType.chinos);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Chinos or Khakis')),
      isSemantics(isSelected: true),
    );
    expect(saveButton(tester).onPressed, isNotNull);

    await tapText(tester, 'Top');
    expect(find.text('Chinos or Khakis'), findsNothing);
    expect(saveButton(tester).onPressed, isNull, reason: 'type cleared');
  });

  testWidgets('with Reduce Motion the types appear and scroll in at once', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await openNewPiece(tester);

    await tester.tap(find.text('Accessory'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Other').hitTestable(), findsOneWidget);
  });

  testWidgets('a pick shows a spinner, then the cutout; Save needs a type', (
    tester,
  ) async {
    final runner = FakeCutoutRunner(autoStatus: null);
    final app = await openNewPiece(tester, runner: runner);

    expect(find.byType(AddPieceScreen), findsOneWidget);
    expect(find.text('New Piece'), findsOneWidget);
    expect(find.byType(FloatingTabBar), findsNothing, reason: 'covered');
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(app.runner.sources, [_shirt.path]);
    expect(saveButton(tester).onPressed, isNull);

    runner.finish(CutoutStatus.ok);
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoActivityIndicator), findsNothing);
    expect(findPieceImage('staging/staged-1/display.png'), findsOneWidget);
    expect(find.bySemanticsLabel('Cutout of the piece'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);

    await tester.tap(find.text('Bottoms'));
    await tester.pumpAndSettle();
    expect(saveButton(tester).onPressed, isNull);
    await tester.tap(find.text('Jeans'));
    await tester.pump();
    expect(saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('Save adds the piece and returns to the grid', (tester) async {
    final app = await openNewPiece(tester);
    await chooseType(tester, GarmentType.sneakers);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(AddPieceScreen), findsNothing);
    expect(app.repository.added.single.id, 'staged-1');
    expect((await app.items()).single.type, GarmentType.sneakers);
    expect(findPieceImage('wardrobe/staged-1/thumb.png'), findsOneWidget);
    expect(find.byType(FloatingTabBar), findsOneWidget);
    expect(app.runner.discarded, isEmpty);
  });

  testWidgets('a failed save says so and leaves Save on to try again', (
    tester,
  ) async {
    final app = await openNewPiece(tester);
    app.repository.failWith = Exception('disk full');
    await chooseType(tester, GarmentType.tShirt);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(AddPieceScreen), findsOneWidget);
    expect(find.text("Couldn't save this piece. Try again."), findsOneWidget);
    expect(saveButton(tester).onPressed, isNotNull);

    app.repository.failWith = null;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(AddPieceScreen), findsNothing);
  });

  testWidgets('Cancel discards the staged files and saves nothing', (
    tester,
  ) async {
    final app = await openNewPiece(tester);
    await tester.tap(find.text('Top'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(AddPieceScreen), findsNothing);
    expect(app.runner.discarded.map((s) => s.id), ['staged-1']);
    expect(await app.items(), isEmpty);
  });

  testWidgets('a tall cutout leaves the category tiles and Save in view', (
    tester,
  ) async {
    const path = 'staging/staged-1/display.png';
    FakePieceImage.tallPaths.add(path);
    addTearDown(FakePieceImage.tallPaths.clear);
    await openNewPiece(tester);
    await tester.runAsync(
      () => precacheImage(
        FakePieceImage(path),
        tester.element(find.byType(AddPieceScreen)),
      ),
    );
    await tester.pumpAndSettle();

    final scroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(AddPieceScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(scroll.position.maxScrollExtent, 0);
    expect(
      tester.getRect(find.text('Accessory')).bottom,
      lessThan(tester.getRect(find.widgetWithText(AppButton, 'Save')).top),
    );
  });

  for (final status in [
    CutoutStatus.lowContrast,
    CutoutStatus.noItem,
    CutoutStatus.fillsFrame,
    CutoutStatus.clutteredBackground,
    CutoutStatus.tooManyPieces,
    CutoutStatus.tooSmall,
    CutoutStatus.cutOff,
  ]) {
    testWidgets(
      'a ${status.name} cutout shows the photo, its tip and retakes',
      (tester) async {
        final app = await openNewPiece(
          tester,
          runner: FakeCutoutRunner(autoStatus: status),
        );
        expect(findPieceImage('staging/staged-1/original.jpg'), findsOneWidget);
        expect(find.text(cutoutTip(status)!), findsOneWidget);
        expect(find.text('Retake'), findsOneWidget);
        expect(find.text('Choose Another'), findsOneWidget);
        expect(find.text('Use Photo As Is'), findsNothing);

        await chooseType(tester, GarmentType.tShirt);
        expect(saveButton(tester).onPressed, isNull);

        app.runner.autoStatus = CutoutStatus.ok;
        app.photos.taken.add(const PickedPhoto('photos/retake.jpg'));
        await tapText(tester, 'Retake');
        expect(app.runner.sources.last, 'photos/retake.jpg');
        expect(app.runner.discarded.map((s) => s.id), ['staged-1']);
        expect(findPieceImage('staging/staged-2/display.png'), findsOneWidget);
        expect(saveButton(tester).onPressed, isNotNull, reason: 'type kept');
      },
    );
  }

  testWidgets('an unreadable photo has its own message and no image', (
    tester,
  ) async {
    final app = await openNewPiece(
      tester,
      runner: FakeCutoutRunner(autoStatus: CutoutStatus.unreadable),
    );
    expect(find.text(cutoutTip(CutoutStatus.unreadable)!), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    app.photos.chosen.add(const PickedPhoto('photos/other.png'));
    app.runner.autoStatus = CutoutStatus.ok;
    await tester.tap(find.text('Choose Another'));
    await tester.pumpAndSettle();
    expect(app.photos.chooseCalls, 2);
    expect(findPieceImage('staging/staged-2/display.png'), findsOneWidget);
  });

  testWidgets('without a camera only Choose Another is offered', (
    tester,
  ) async {
    await openNewPiece(
      tester,
      canTakePhoto: false,
      runner: FakeCutoutRunner(autoStatus: CutoutStatus.lowContrast),
    );
    expect(find.text('Retake'), findsNothing);
    expect(find.text('Choose Another'), findsOneWidget);
  });

  testWidgets('a denied camera explains how to turn it on', (tester) async {
    await pumpTestApp(
      tester,
      size: _phone,
      photos: FakePhotoSource(cameraDenied: true),
    );
    await openTab(tester, 'Wardrobe');
    await tapAddAPiece(tester);
    await tester.tap(find.text('Take Photo'));
    await tester.pumpAndSettle();

    expect(find.text('Camera Is Off'), findsOneWidget);
    expect(find.text('Turn it on in Settings to take photos.'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Camera Is Off'), findsNothing);
    expect(find.text(backgroundTip), findsOneWidget, reason: 'still empty');
  });

  for (final scale in [2.0, 3.0]) {
    testWidgets('New Piece lays out at ${scale}x text without overflow', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openNewPiece(
        tester,
        runner: FakeCutoutRunner(autoStatus: CutoutStatus.noItem),
      );
      expect(tester.takeException(), isNull);
      // Accessory at the bottom edge: its types must scroll up into view.
      await Scrollable.ensureVisible(
        tester.element(find.text('Accessory')),
        alignment: 1,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accessory'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Type').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('empty New Piece lays out at 3x text and meets tap targets', (
    tester,
  ) async {
    await pumpTestApp(tester, size: _phone);
    await openTab(tester, 'Wardrobe');
    await tapAddAPiece(tester);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));

    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('tap targets on New Piece are at least 44 pt', (tester) async {
    await openNewPiece(
      tester,
      runner: FakeCutoutRunner(autoStatus: CutoutStatus.lowContrast),
    );
    await tapText(tester, 'Top');
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  });

  group('hint under Save', () {
    testWidgets('says what Save needs until it turns on', (tester) async {
      final photos = FakePhotoSource()..chosen.add(_shirt);
      await pumpTestApp(tester, size: _phone, photos: photos);
      await openTab(tester, 'Wardrobe');
      await tapAddAPiece(tester);
      expect(hint(tester), 'Add a photo and choose a category.');

      await tester.tap(find.text('Top'));
      await tester.pumpAndSettle();
      expect(hint(tester), 'Add a photo and choose a type.');

      await chooseType(tester, GarmentType.tShirt);
      expect(hint(tester), 'Add a photo.');

      await tapText(tester, 'Choose Photo');
      expect(saveButton(tester).onPressed, isNotNull);
      expect(hint(tester), isNull);
    });

    testWidgets('a photo without a category asks for one', (tester) async {
      await openNewPiece(tester);
      expect(hint(tester), 'Choose a category.');
    });

    testWidgets('hides after a failed cutout, whose tip already shows', (
      tester,
    ) async {
      await openNewPiece(
        tester,
        runner: FakeCutoutRunner(autoStatus: CutoutStatus.noItem),
      );
      expect(find.text(cutoutTip(CutoutStatus.noItem)!), findsOneWidget);
      expect(hint(tester), isNull);
    });

    test('is empty while saving and once Save is on', () {
      const staged = StagedPiece(
        id: 's',
        status: CutoutStatus.ok,
        previewPath: 'p',
      );
      for (final phase in [
        AddPiecePhase.saving,
        AddPiecePhase.saved,
        AddPiecePhase.ready,
      ]) {
        expect(
          saveHint(
            AddPieceState(
              phase: phase,
              staged: staged,
              category: ClothingCategory.top,
              type: GarmentType.tShirt,
            ),
          ),
          isNull,
        );
      }
    });
  });

  testWidgets('a second tap while the picker is open opens nothing', (
    tester,
  ) async {
    final photos = FakePhotoSource()
      ..chosen.add(_shirt)
      ..hold = Completer<void>();
    final app = await pumpTestApp(tester, size: _phone, photos: photos);
    await openTab(tester, 'Wardrobe');
    await tapAddAPiece(tester);

    await tester.tap(find.text('Choose Photo'));
    await tester.pump();
    await tester.tap(find.text('Choose Photo'), warnIfMissed: false);
    await tester.tap(find.text('Take Photo'), warnIfMissed: false);
    await tester.pump();
    expect(photos.chooseCalls, 1);
    expect(photos.takeCalls, 0);
    expect(
      tester
          .widget<AppButton>(find.widgetWithText(AppButton, 'Choose Photo'))
          .onPressed,
      isNull,
    );

    photos.hold!.complete();
    await tester.pumpAndSettle();
    expect(app.runner.sources, [_shirt.path]);
    expect(find.text('Choose Another'), findsOneWidget);
    expect(
      tester
          .widget<AppButton>(find.widgetWithText(AppButton, 'Choose Another'))
          .onPressed,
      isNotNull,
    );
  });

  group('a photo already in the wardrobe', () {
    final saved = testItem('a', ClothingCategory.top);
    AppButton button(WidgetTester tester, String label) =>
        tester.widget<AppButton>(find.widgetWithText(AppButton, label));

    void expectDuplicate(WidgetTester tester) {
      expect(find.text(duplicatePhotoTip), findsOneWidget);
      expect(findPieceImage('staging/staged-1/display.png'), findsOneWidget);
      expect(find.bySemanticsLabel('Cutout of the piece'), findsOneWidget);
      expect(saveButton(tester).onPressed, isNull);
      expect(hint(tester), isNull);
      expect(button(tester, 'Retake').kind, AppButtonKind.filled);
      expect(button(tester, 'Choose Another').kind, AppButtonKind.tinted);
    }

    testWidgets('shows its tip after the spinner, in any category', (
      tester,
    ) async {
      final photos = FakePhotoSource()..chosen.add(_shirt);
      final app = await pumpTestApp(
        tester,
        size: _phone,
        photos: photos,
        items: [saved],
      );
      app.repository.photoOf['staged-1'] = 'photo-a';
      app.repository.hasher.hold = Completer<void>();
      await openTab(tester, 'Wardrobe');
      await tapAddAPiece(tester);
      await tester.tap(find.text('Choose Photo'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
      expect(find.text(duplicatePhotoTip), findsNothing);

      app.repository.hasher.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoActivityIndicator), findsNothing);
      for (final type in [GarmentType.sneakers, GarmentType.tShirt]) {
        await chooseType(tester, type);
        expectDuplicate(tester);
      }
      expect((await app.items()).map((i) => i.id), ['a']);
    });

    testWidgets('Choose Another with a new photo turns Save on', (
      tester,
    ) async {
      final app = await openNewPiece(
        tester,
        items: [saved],
        photoOf: {'staged-1': 'photo-a'},
      );
      await chooseType(tester, GarmentType.tShirt);
      expectDuplicate(tester);

      app.photos.chosen.add(const PickedPhoto('photos/other.jpg'));
      await tapText(tester, 'Choose Another');
      await tester.pumpAndSettle();
      expect(app.runner.discarded.map((s) => s.id), ['staged-1']);
      expect(find.text(duplicatePhotoTip), findsNothing);
      expect(findPieceImage('staging/staged-2/display.png'), findsOneWidget);
      expect(saveButton(tester).onPressed, isNotNull);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.byType(AddPieceScreen), findsNothing);
      expect((await app.items()).map((i) => i.id), ['staged-2', 'a']);
    });

    testWidgets('Retake replaces the photo', (tester) async {
      final app = await openNewPiece(
        tester,
        items: [saved],
        photoOf: {'staged-1': 'photo-a'},
      );
      app.photos.taken.add(const PickedPhoto('photos/retake.jpg'));
      await tester.tap(find.text('Retake'));
      await tester.pumpAndSettle();
      expect(app.runner.sources.last, 'photos/retake.jpg');
      expect(app.runner.discarded.map((s) => s.id), ['staged-1']);
      expect(find.text(duplicatePhotoTip), findsNothing);
    });

    testWidgets('Cancel discards the staged files and adds nothing', (
      tester,
    ) async {
      final app = await openNewPiece(
        tester,
        items: [saved],
        photoOf: {'staged-1': 'photo-a'},
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(AddPieceScreen), findsNothing);
      expect(app.runner.discarded.map((s) => s.id), ['staged-1']);
      expect((await app.items()).map((i) => i.id), ['a']);
    });

    testWidgets('a copy saved meanwhile is caught at Save', (tester) async {
      final app = await openNewPiece(tester);
      await chooseType(tester, GarmentType.tShirt);
      expect(saveButton(tester).onPressed, isNotNull);

      await app.repository.seed([saved]);
      app.repository.photoOf['staged-1'] = 'photo-a';
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.byType(AddPieceScreen), findsOneWidget);
      expectDuplicate(tester);
      expect(app.runner.discarded, isEmpty);
      expect((await app.items()).map((i) => i.id), ['a']);
    });

    testWidgets('a copy caught at Save that lost the files shows a warning', (
      tester,
    ) async {
      final app = await openNewPiece(tester);
      await chooseType(tester, GarmentType.tShirt);

      app.repository.photoOf
        ..['b'] = 'same-photo'
        ..['staged-1'] = 'same-photo';
      await app.repository.seed([testItem('b', ClothingCategory.shoes)]);
      app.runner.filesIntact = false;
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.byType(AddPieceScreen), findsOneWidget);
      expect(find.text(duplicatePhotoTip), findsOneWidget);
      expect(
        find.byIcon(CupertinoIcons.exclamationmark_triangle),
        findsOneWidget,
      );
      expect(findPieceImage('staging/staged-1/display.png'), findsNothing);
      expect(saveButton(tester).onPressed, isNull);
      expect(hint(tester), isNull);
      expect(button(tester, 'Retake').kind, AppButtonKind.filled);
      expect(app.runner.discarded.map((s) => s.id), ['staged-1']);
      expect((await app.items()).map((i) => i.id), ['b']);
    });

    testWidgets('a deleted piece can be added again', (tester) async {
      final app = await openNewPiece(
        tester,
        items: [saved],
        photoOf: {'staged-1': 'photo-a'},
      );
      expect(find.text(duplicatePhotoTip), findsOneWidget);
      await app.repository.deleteItem('a');

      app.repository.photoOf['staged-2'] = 'photo-a';
      app.photos.chosen.add(_shirt);
      await tapText(tester, 'Choose Another');
      await tester.pumpAndSettle();
      expect(find.text(duplicatePhotoTip), findsNothing);
      await chooseType(tester, GarmentType.tShirt);
      expect(saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('looks the same in dark mode', (tester) async {
      final app = await openNewPiece(
        tester,
        items: [saved],
        photoOf: {'staged-1': 'photo-a'},
      );
      ProviderScope.containerOf(tester.element(find.byType(AddPieceScreen)))
          .read(appBrightnessProvider.notifier)
          .setDark(true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await chooseType(tester, GarmentType.tShirt);
      expectDuplicate(tester);
      final tip = tester.widget<Text>(find.text(duplicatePhotoTip));
      expect(
        tip.style!.color!.toARGB32(),
        AppColors.secondaryText.darkColor.toARGB32(),
      );
      expect(app.runner.discarded, isEmpty);
    });
  });

  testWidgets('VoiceOver announces each tip when it appears', (tester) async {
    final handle = tester.ensureSemantics();
    final app = await openNewPiece(
      tester,
      runner: FakeCutoutRunner(autoStatus: CutoutStatus.lowContrast),
      items: [testItem('a', ClothingCategory.top)],
      photoOf: {'staged-2': 'photo-a'},
    );
    final failed = cutoutTip(CutoutStatus.lowContrast)!;
    expect(
      tester.getSemantics(find.text(failed)),
      isSemantics(label: failed, isLiveRegion: true),
    );

    app.runner.autoStatus = CutoutStatus.ok;
    app.photos.chosen.add(_shirt);
    await tester.tap(find.text('Choose Another'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text(duplicatePhotoTip)),
      isSemantics(label: duplicatePhotoTip, isLiveRegion: true),
    );
    handle.dispose();
  });

  group('in dark mode the preview draws in light-surface colours', () {
    Future<void> openDark(WidgetTester tester, FakeCutoutRunner runner) async {
      final photos = FakePhotoSource()..chosen.add(_shirt);
      await pumpTestApp(tester, size: _phone, photos: photos, runner: runner);
      ProviderScope.containerOf(tester.element(find.byType(FloatingTabBar)))
          .read(appBrightnessProvider.notifier)
          .setDark(true);
      await tester.pumpAndSettle();
      await openTab(tester, 'Wardrobe');
      await tapAddAPiece(tester);
      await tester.tap(find.text('Choose Photo'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    final lightGrey = AppColors.secondaryText.color.toARGB32();

    testWidgets('the spinner', (tester) async {
      final runner = FakeCutoutRunner(autoStatus: null);
      await openDark(tester, runner);
      final spinner = tester.widget<CupertinoActivityIndicator>(
        find.byType(CupertinoActivityIndicator),
      );
      expect(spinner.color!.toARGB32(), lightGrey);
      runner.finish(CutoutStatus.ok);
      await tester.pumpAndSettle();
    });

    testWidgets('the warning for an unreadable photo', (tester) async {
      await openDark(
        tester,
        FakeCutoutRunner(autoStatus: CutoutStatus.unreadable),
      );
      await tester.pumpAndSettle();
      final icon = tester.widget<Icon>(
        find.byIcon(CupertinoIcons.exclamationmark_triangle),
      );
      expect(icon.color!.toARGB32(), lightGrey);
    });
  });
}
