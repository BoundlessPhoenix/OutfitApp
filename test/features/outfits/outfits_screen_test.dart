import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/features/outfits/outfit_preview_models.dart';
import 'package:outfit_app/features/outfits/outfits_screen.dart';
import 'package:outfit_app/features/outfits/sample_outfits.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';

Future<void> pumpOutfits(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const CupertinoApp(home: OutfitsScreen()));
  await tester.pumpAndSettle();
}

final card = find.byType(OutfitCard);

SampleOutfit shownOutfit(WidgetTester tester) =>
    tester.widget<OutfitCard>(card).outfit;

final everyday = sampleOccasions.first;

void main() {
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

  testWidgets('outfit fills the screen without scrolling at normal text', (
    tester,
  ) async {
    await pumpOutfits(tester);

    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(OutfitDeck),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.maxScrollExtent, 0);
    expect(tester.getSize(card).height, greaterThan(500));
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
    expect(find.text('Next'), findsOneWidget);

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

  testWidgets('the occasion sheet switches outfits', (tester) async {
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

    await tester.tap(find.text(everyday.label));
    await tester.pumpAndSettle();
    expect(find.text('Choose an occasion'), findsOneWidget);
    for (final o in sampleOccasions.skip(1)) {
      expect(find.text(o.label), findsOneWidget);
    }

    await tester.tap(find.text(interview.label));
    await tester.pumpAndSettle();
    expect(find.text('Choose an occasion'), findsNothing);
    expect(find.text(interview.label), findsOneWidget);
    expect(shownOutfit(tester), interview.outfits[0]);
  });

  testWidgets('cancelling the occasion sheet keeps the outfit', (tester) async {
    await pumpOutfits(tester);

    await tester.tap(find.text(everyday.label));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Choose an occasion'), findsNothing);
    expect(shownOutfit(tester), everyday.outfits[0]);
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
