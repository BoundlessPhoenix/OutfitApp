import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';

import '../helpers/fixture_wardrobe.dart';
import '../helpers/test_app.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  Size size = const Size(393, 852),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpTestApp(tester, items: fixtureWardrobe, outfitSeed: fixtureSeed);
  await tester.pumpAndSettle();
}

ScrollPosition tabPages(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(PageView),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

final card = find.byType(OutfitCard);

/// The deck's own vertical scroll view, outside the card.
ScrollPosition deckScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(OutfitDeck),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// A point on the part of the card the deck shows.
Offset visibleCardPoint(WidgetTester tester) {
  final shown = tester
      .getRect(card)
      .intersect(tester.getRect(find.byType(OutfitDeck)));
  return shown.center;
}

void main() {
  setUp(() => OutfitDeck.nudged = true);

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    group('beside the outfit card (${kind.name})', () {
      for (final side in ['left', 'right']) {
        testWidgets('a drag in the $side margin changes the tab', (
          tester,
        ) async {
          await pumpApp(tester);
          final rest = tester.getRect(card);
          final x = side == 'left'
              ? rest.left - AppOutfitCard.sideMargin / 2
              : rest.right + AppOutfitCard.sideMargin / 2;

          final gesture = await tester.startGesture(
            Offset(x, rest.center.dy),
            kind: kind,
          );
          await gesture.moveBy(const Offset(-40, 0));
          await gesture.moveBy(const Offset(-160, 0));
          await tester.pump();
          final scrolled = tabPages(tester).pixels;
          expect(scrolled, greaterThan(100));
          // The card rides along with its page but isn't swiped itself.
          expect(tester.getRect(card), rest.shift(Offset(-scrolled, 0)));
          await gesture.up();
          await tester.pumpAndSettle();

          expect(tabPages(tester).pixels, tabPages(tester).viewportDimension);
          expect(
            tester
                .widget<OutfitCard>(
                  find.byType(OutfitCard, skipOffstage: false),
                )
                .outfit
                .ids,
            fixtureIdea(0),
          );
        });
      }

      testWidgets('a drag on the card moves the card, not the tabs', (
        tester,
      ) async {
        await pumpApp(tester);
        final rest = tester.getRect(card);

        final gesture = await tester.startGesture(rest.center, kind: kind);
        await gesture.moveBy(const Offset(-30, 0));
        await gesture.moveBy(const Offset(-40, 0));
        await tester.pump();
        expect(tabPages(tester).pixels, 0);
        expect(tester.getCenter(card).dx, lessThan(rest.center.dx - 20));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(tabPages(tester).pixels, 0);
      });
    });
  }

  group('on a short screen at large text (320x568, 3x)', () {
    Future<void> pumpShort(WidgetTester tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester, size: const Size(320, 568));
    }

    testWidgets('the art keeps its floor and the deck scrolls instead', (
      tester,
    ) async {
      await pumpShort(tester);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(card).height, OutfitCard.minHeight);
      final outfit = tester.widget<OutfitCard>(card).outfit;
      expect(
        OutfitCard.artUnitFor(outfit, OutfitCard.minHeight),
        // Within rounding of the floor.
        greaterThanOrEqualTo(AppOutfitCard.minArtUnit - 1e-9),
      );
      expect(deckScroll(tester).maxScrollExtent, greaterThan(0));
    });

    testWidgets('the rest of the card scrolls into view', (tester) async {
      await pumpShort(tester);
      final deck = tester.getRect(find.byType(OutfitDeck));
      expect(tester.getRect(card).bottom, greaterThan(deck.bottom));

      // Pictures alone never overflow the card, so the drag reaches the deck.
      final inner = find.descendant(
        of: card,
        matching: find.byType(Scrollable),
      );
      expect(tester.state<ScrollableState>(inner).position.maxScrollExtent, 0);
      await tester.dragFrom(visibleCardPoint(tester), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(deckScroll(tester).pixels, deckScroll(tester).maxScrollExtent);
      expect(tester.getRect(card).bottom, lessThan(deck.bottom));
      expect(tabPages(tester).pixels, 0);
    });

    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets('a margin drag still changes the tab (${kind.name})', (
        tester,
      ) async {
        await pumpShort(tester);
        final deck = tester.getRect(find.byType(OutfitDeck));
        final x = tester.getRect(card).left - AppOutfitCard.sideMargin / 2;

        final gesture = await tester.startGesture(
          Offset(x, deck.center.dy),
          kind: kind,
        );
        await gesture.moveBy(const Offset(-40, 0));
        await gesture.moveBy(const Offset(-160, 0));
        await tester.pump();
        expect(tabPages(tester).pixels, greaterThan(100));
        expect(deckScroll(tester).pixels, 0);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(tabPages(tester).pixels, tabPages(tester).viewportDimension);
      });
    }

    testWidgets('tapping and swiping the card still work', (tester) async {
      await pumpShort(tester);
      final name = tester
          .widget<OutfitCard>(card)
          .outfit
          .pieces
          .first
          .category
          .label;

      await tester.tapAt(visibleCardPoint(tester));
      await tester.pumpAndSettle();
      expect(find.text(name), findsOneWidget);

      final gesture = await tester.startGesture(visibleCardPoint(tester));
      await gesture.moveBy(const Offset(30, 0));
      await gesture.moveBy(const Offset(170, 0));
      await tester.pump();
      expect(find.text('Save'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tabPages(tester).pixels, 0);
      expect(tester.widget<OutfitCard>(card).outfit.ids, fixtureIdea(1));
      expect(tester.takeException(), isNull);
    });
  });
}
