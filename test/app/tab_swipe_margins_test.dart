import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/app.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/features/outfits/sample_outfits.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';

Future<void> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: OutfitApp()));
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
                .outfit,
            sampleOccasions.first.outfits.first,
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
}
