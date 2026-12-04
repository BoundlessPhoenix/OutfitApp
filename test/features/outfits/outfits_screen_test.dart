import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/features/outfits/outfit_preview_models.dart';
import 'package:outfit_app/features/outfits/outfits_screen.dart';
import 'package:outfit_app/features/outfits/sample_outfits.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/outfits/widgets/swipe_wash.dart';

Future<void> pumpOutfits(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const CupertinoApp(home: OutfitsScreen()));
  await tester.pumpAndSettle();
}

Future<void> pumpOutfitsNoSettle(
  WidgetTester tester, {
  bool reduceMotion = false,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    CupertinoApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(reduceMotion: reduceMotion),
        child: child!,
      ),
      home: const OutfitsScreen(),
    ),
  );
  // The nudge's ticker starts on the frame after the first.
  await tester.pump();
}

final card = find.byType(OutfitCard);

SampleOutfit shownOutfit(WidgetTester tester) =>
    tester.widget<OutfitCard>(card).outfit;

final everyday = sampleOccasions.first;

final sheetTitle = find.text('Occasion');

Finder get sheet => find.ancestor(
  of: sheetTitle,
  matching: find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.scopesRoute == true,
  ),
);

Finder tile(String label) => find.ancestor(
  of: find.descendant(of: sheet, matching: find.text(label)),
  matching: find.byType(CupertinoButton),
);

void main() {
  setUp(() => OutfitDeck.nudged = true);

  testWidgets('pieces stack head to toe: outerwear, top, bottom, shoes', (
    tester,
  ) async {
    await pumpOutfits(tester);

    final rows = tester.widgetList<PieceRow>(find.byType(PieceRow)).toList();
    final slots = [for (final r in rows) r.piece.slot];
    expect(slots, [
      PieceSlot.outerwear,
      PieceSlot.top,
      PieceSlot.bottom,
      PieceSlot.shoes,
    ]);

    double topOf(PieceSlot slot) => tester
        .getTopLeft(
          find.byWidgetPredicate((w) => w is PieceRow && w.piece.slot == slot),
        )
        .dy;
    expect(topOf(PieceSlot.outerwear), lessThan(topOf(PieceSlot.top)));
    expect(topOf(PieceSlot.top), lessThan(topOf(PieceSlot.bottom)));
    expect(topOf(PieceSlot.bottom), lessThan(topOf(PieceSlot.shoes)));
  });

  test('body order holds even when sample data is out of order', () {
    const shoes = SamplePiece(
      name: 'Shoes',
      slot: PieceSlot.shoes,
      shape: PieceShape.sneakers,
      color: SampleColors.white,
    );
    const top = SamplePiece(
      name: 'Top',
      slot: PieceSlot.top,
      shape: PieceShape.tee,
      color: SampleColors.white,
    );
    const outfit = SampleOutfit(pieces: [shoes, top]);
    expect(outfit.piecesInBodyOrder, [top, shoes]);
  });

  for (final scale in [1.0, 3.0]) {
    testWidgets('the card keeps one size for every outfit and occasion '
        '(${scale}x text)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpOutfits(tester);
      final rect = tester.getRect(card);
      final screen = tester.view.physicalSize.width;

      expect(rect.left, AppOutfitCard.sideMargin);
      expect(screen - rect.right, AppOutfitCard.sideMargin);
      expect(AppOutfitCard.sideMargin, greaterThanOrEqualTo(32));
      if (scale == 1) expect(rect.height, greaterThan(500));

      var current = everyday;
      for (final occasion in sampleOccasions) {
        if (occasion != current) {
          await tester.tap(find.text(current.label));
          await tester.pumpAndSettle();
          await tester.ensureVisible(tile(occasion.label));
          await tester.pumpAndSettle();
          await tester.tap(tile(occasion.label));
          await tester.pumpAndSettle();
          current = occasion;
        }
        for (final outfit in occasion.outfits) {
          expect(shownOutfit(tester), outfit);
          expect(tester.getRect(card), rect, reason: occasion.label);
          // Pictures fit without scrolling inside the card.
          final inner = tester.state<ScrollableState>(
            find.descendant(of: card, matching: find.byType(Scrollable)),
          );
          expect(
            inner.position.maxScrollExtent,
            closeTo(0, 0.01),
            reason: occasion.label,
          );
          await tester.fling(card, const Offset(-200, 0), 1500);
          await tester.pumpAndSettle();
        }
      }
    });
  }

  testWidgets('pictures alone never make the card scroll inside', (
    tester,
  ) async {
    await pumpOutfits(tester);
    final inner = find.descendant(of: card, matching: find.byType(Scrollable));
    for (var i = 0; i < everyday.outfits.length; i++) {
      final position = tester.state<ScrollableState>(inner).position;
      expect(position.maxScrollExtent, 0, reason: 'outfit $i');
      await tester.drag(card, const Offset(0, -200));
      await tester.pump();
      expect(position.pixels, 0, reason: 'outfit $i');
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(card));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(const Offset(-200, 0));
      await gesture.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('names are hidden until the outfit is tapped', (tester) async {
    await pumpOutfits(tester);
    final name = everyday.outfits.first.pieces.first.name;
    expect(find.text(name), findsNothing);

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(name)).dx,
      greaterThan(tester.getCenter(card).dx),
    );

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text(name), findsNothing);
  });

  testWidgets('with Reduce Motion, names and swipes snap without animating', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CupertinoApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(reduceMotion: true),
          child: child!,
        ),
        home: const OutfitsScreen(),
      ),
    );
    await tester.pumpAndSettle();
    final name = everyday.outfits.first.pieces.first.name;
    final before = tester.getTopLeft(card);

    await tester.tap(card);
    await tester.pump();
    final shownAt = tester.getTopLeft(find.text(name));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text(name)), shownAt);

    await tester.timedDrag(
      card,
      const Offset(60, 0),
      const Duration(milliseconds: 600),
    );
    await tester.pump();
    expect(tester.getTopLeft(card), before);

    await tester.fling(card, const Offset(-200, 0), 1500);
    await tester.pump();
    await tester.pump();
    expect(shownOutfit(tester), everyday.outfits[1]);
    final landedAt = tester.getTopLeft(card);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(card), landedAt);
  });

  testWidgets('swiping right past the threshold saves and shows the next', (
    tester,
  ) async {
    await pumpOutfits(tester);
    expect(shownOutfit(tester), everyday.outfits[0]);

    final gesture = await tester.startGesture(tester.getCenter(card));
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveBy(const Offset(170, 0));
    await tester.pump();
    expect(find.text('Save'), findsOneWidget);

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Saved'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsNothing);
    expect(card, findsOneWidget);
    expect(shownOutfit(tester), everyday.outfits[1]);
  });

  testWidgets('swiping left shows the next idea without saving', (
    tester,
  ) async {
    await pumpOutfits(tester);

    final gesture = await tester.startGesture(tester.getCenter(card));
    await gesture.moveBy(const Offset(-30, 0));
    await gesture.moveBy(const Offset(-170, 0));
    await tester.pump();
    expect(find.text('Skip'), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsNothing);
    expect(shownOutfit(tester), everyday.outfits[1]);
  });

  testWidgets('a quick short fling also counts as a swipe', (tester) async {
    await pumpOutfits(tester);

    await tester.fling(card, const Offset(-80, 0), 1500);
    await tester.pumpAndSettle();
    expect(shownOutfit(tester), everyday.outfits[1]);
  });

  testWidgets('a short slow drag springs back to the same outfit', (
    tester,
  ) async {
    await pumpOutfits(tester);
    final before = tester.getTopLeft(card);

    await tester.timedDrag(
      card,
      const Offset(60, 0),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();

    expect(card, findsOneWidget);
    expect(shownOutfit(tester), everyday.outfits[0]);
    expect(tester.getTopLeft(card), before);
  });

  testWidgets('a swipe or a new occasion goes back to pictures only', (
    tester,
  ) async {
    await pumpOutfits(tester);
    String firstName(SampleOutfit o) => o.pieces.first.name;

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text(firstName(everyday.outfits[0])), findsOneWidget);

    await tester.fling(card, const Offset(200, 0), 1500);
    await tester.pumpAndSettle();
    expect(shownOutfit(tester), everyday.outfits[1]);
    expect(find.text(firstName(everyday.outfits[1])), findsNothing);

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text(firstName(everyday.outfits[1])), findsOneWidget);

    final interview = sampleOccasions[1];
    await tester.tap(find.text(everyday.label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(interview.label));
    await tester.pumpAndSettle();
    expect(shownOutfit(tester), interview.outfits[0]);
    expect(find.text(firstName(interview.outfits[0])), findsNothing);
  });

  testWidgets('swipes cycle back to the first idea', (tester) async {
    await pumpOutfits(tester);

    for (var i = 0; i < everyday.outfits.length; i++) {
      await tester.fling(card, const Offset(-200, 0), 1500);
      await tester.pumpAndSettle();
    }
    expect(shownOutfit(tester), everyday.outfits[0]);
  });

  testWidgets('VoiceOver actions save or skip without swiping', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpOutfits(tester);

    tester.semantics.customAction(
      find.semantics.byLabel('Outfit idea'),
      OutfitDeck.saveAction,
    );
    await tester.pumpAndSettle();
    expect(shownOutfit(tester), everyday.outfits[1]);

    tester.semantics.customAction(
      find.semantics.byLabel('Outfit idea'),
      OutfitDeck.skipAction,
    );
    await tester.pumpAndSettle();
    expect(shownOutfit(tester), everyday.outfits[0]);
    handle.dispose();
  });

  testWidgets('the occasion sheet shows a tile per occasion and switches', (
    tester,
  ) async {
    await pumpOutfits(tester);
    final interview = sampleOccasions[1];
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Scrollable &&
            axisDirectionToAxis(w.axisDirection) == Axis.horizontal,
      ),
      findsNothing,
    );
    final handle = tester.ensureSemantics();

    await tester.tap(find.text(everyday.label));
    await tester.pumpAndSettle();
    expect(sheetTitle, findsOneWidget);
    for (final o in sampleOccasions) {
      expect(find.semantics.byLabel(o.label), findsOne, reason: o.label);
      expect(
        find.descendant(of: sheet, matching: find.byIcon(o.icon)),
        findsOneWidget,
        reason: o.label,
      );
    }
    expect(find.byIcon(CupertinoIcons.checkmark_circle_fill), findsOneWidget);
    expect(
      tester.getSemantics(tile(everyday.label)),
      isSemantics(isButton: true, isSelected: true, hasSelectedState: true),
    );
    expect(
      tester.getSemantics(tile(interview.label)),
      isSemantics(isButton: true, isSelected: false, hasSelectedState: true),
    );
    handle.dispose();

    await tester.tap(tile(interview.label));
    await tester.pumpAndSettle();
    expect(sheetTitle, findsNothing);
    expect(find.text(interview.label), findsOneWidget);
    expect(shownOutfit(tester), interview.outfits[0]);
  });

  testWidgets('tapping outside the occasion sheet closes it', (tester) async {
    await pumpOutfits(tester);

    await tester.tap(find.text(everyday.label));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();

    expect(sheetTitle, findsNothing);
    expect(shownOutfit(tester), everyday.outfits[0]);
  });

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('dragging the occasion sheet down closes it (${kind.name})', (
      tester,
    ) async {
      await pumpOutfits(tester);
      await tester.tap(find.text(everyday.label));
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(sheetTitle);

      final nudge = await tester.startGesture(top, kind: kind);
      for (var i = 0; i < 6; i++) {
        await nudge.moveBy(const Offset(0, 5));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await nudge.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(sheetTitle), top);

      await tester.dragFrom(top, const Offset(0, 300), kind: kind);
      await tester.pumpAndSettle();
      expect(sheetTitle, findsNothing);
      expect(shownOutfit(tester), everyday.outfits[0]);
    });
  }

  group('page wash', () {
    Color? washColor(WidgetTester tester) {
      final boxes = find.descendant(
        of: find.byType(SwipeWash),
        matching: find.byType(ColoredBox),
      );
      return boxes.evaluate().isEmpty
          ? null
          : tester.widget<ColoredBox>(boxes.first).color;
    }

    testWidgets('tints toward save in step with the drag, then fades away', (
      tester,
    ) async {
      await pumpOutfits(tester);
      expect(washColor(tester), isNull);
      final full = AppColors.saveWash.color;

      final gesture = await tester.startGesture(tester.getCenter(card));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      final part = washColor(tester)!;
      expect(tester.getRect(find.byType(SwipeWash)).top, 0);
      expect(
        tester
            .widget<CupertinoNavigationBar>(find.byType(CupertinoNavigationBar))
            .backgroundColor!
            .a,
        0,
      );
      expect(part.toARGB32() & 0xFFFFFF, full.toARGB32() & 0xFFFFFF);
      expect(part.a, greaterThan(0));
      expect(part.a, lessThan(full.a * 0.7));

      await gesture.moveBy(const Offset(200, 0));
      await tester.pump();
      expect(washColor(tester)!.a, closeTo(full.a, 0.01));
      expect(find.text('Save'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.heart_fill), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(washColor(tester), isNull);
      expect(find.text('Save'), findsNothing);
    });

    testWidgets('tints toward skip when dragged left and clears on release', (
      tester,
    ) async {
      await pumpOutfits(tester);

      final gesture = await tester.startGesture(tester.getCenter(card));
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      final color = washColor(tester)!;
      expect(
        color.toARGB32() & 0xFFFFFF,
        AppColors.skipWash.color.toARGB32() & 0xFFFFFF,
      );
      expect(find.text('Save'), findsNothing);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(washColor(tester), isNull);
      expect(shownOutfit(tester), everyday.outfits[0]);
    });

    testWidgets('the Save and Skip labels sit clear of the dragged card', (
      tester,
    ) async {
      await pumpOutfits(tester);
      final rest = tester.getRect(card);

      for (final dx in [200.0, -200.0]) {
        final gesture = await tester.startGesture(tester.getCenter(card));
        await gesture.moveBy(Offset(dx.sign * 30, 0));
        await gesture.moveBy(Offset(dx.sign * 110, 0));
        await tester.pump();
        final label = tester.getRect(find.text(dx > 0 ? 'Save' : 'Skip'));
        // The card's edges along its centre line, ignoring the tilt.
        final shift = tester.getCenter(card).dx - rest.center.dx;
        if (dx > 0) {
          expect(label.right, lessThanOrEqualTo(rest.left + shift));
        } else {
          expect(label.left, greaterThanOrEqualTo(rest.right + shift));
        }
        await gesture.up();
        await tester.pumpAndSettle();
      }
    });
  });

  group('first-run nudge', () {
    setUp(() => OutfitDeck.nudged = false);

    testWidgets('leans right, then left, then settles, once per run', (
      tester,
    ) async {
      await pumpOutfitsNoSettle(tester);
      final rest = tester.getTopLeft(card).dx;

      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getTopLeft(card).dx, greaterThan(rest + 20));
      expect(find.text('Save'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 550));
      expect(tester.getTopLeft(card).dx, lessThan(rest - 20));
      expect(find.text('Skip'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(tester.getTopLeft(card).dx, rest);
      expect(shownOutfit(tester), everyday.outfits[0]);
      expect(OutfitDeck.nudged, isTrue);

      await tester.pumpWidget(const SizedBox());
      await pumpOutfitsNoSettle(tester);
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getTopLeft(card).dx, rest);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('is skipped under Reduce Motion', (tester) async {
      await pumpOutfitsNoSettle(tester, reduceMotion: true);
      final rest = tester.getTopLeft(card).dx;

      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getTopLeft(card).dx, rest);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a drag during the nudge takes over', (tester) async {
      await pumpOutfitsNoSettle(tester);
      await tester.pump(const Duration(milliseconds: 400));

      await tester.fling(card, const Offset(-200, 0), 1500);
      await tester.pumpAndSettle();
      expect(shownOutfit(tester), everyday.outfits[1]);
    });
  });

  test('every sample occasion has at least one outfit', () {
    for (final occasion in sampleOccasions) {
      expect(occasion.outfits, isNotEmpty, reason: occasion.label);
    }
  });

  for (final scale in [2.0, 3.0]) {
    testWidgets('lays out at ${scale}x text, with and without names', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpOutfits(tester);
      expect(tester.takeException(), isNull);

      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(everyday.outfits.first.pieces.first.name), findsOne);

      await tester.tap(find.text(everyday.label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('builds in ${brightness.name} mode', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpOutfits(tester);

      expect(CupertinoTheme.brightnessOf(tester.element(card)), brightness);
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
