import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/app.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/shell/tab_shell.dart';
import 'package:outfit_app/features/outfits/outfits_screen.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/settings/settings_screen.dart';

Future<void> pumpAppAt(WidgetTester tester, String route) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: OutfitApp()));
  await tester.pumpAndSettle();
  await goTo(tester, route);
}

Future<void> goTo(WidgetTester tester, String route) async {
  GoRouter.of(tester.element(find.byType(TabShell))).go(route);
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

void main() {
  group('tab swipes stop at the first and last tab', () {
    for (final kind in [
      PointerDeviceKind.touch,
      PointerDeviceKind.mouse,
      PointerDeviceKind.trackpad,
    ]) {
      testWidgets('with ${kind.name}', (tester) async {
        await pumpAppAt(tester, AppRoutes.outfits);

        final aboveCard =
            tester.getRect(find.byType(OutfitCard)).topCenter -
            const Offset(0, 70);
        var gesture = await tester.startGesture(aboveCard, kind: kind);
        await gesture.moveBy(const Offset(40, 0));
        await gesture.moveBy(const Offset(120, 0));
        await tester.pump();
        expect(tabPages(tester).pixels, tabPages(tester).minScrollExtent);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byType(OutfitsScreen), findsOneWidget);

        await goTo(tester, AppRoutes.settings);
        gesture = await tester.startGesture(const Offset(200, 600), kind: kind);
        await gesture.moveBy(const Offset(-40, 0));
        await gesture.moveBy(const Offset(-120, 0));
        await tester.pump();
        expect(tabPages(tester).pixels, tabPages(tester).maxScrollExtent);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byType(SettingsScreen), findsOneWidget);
      });
    }

    testWidgets('with a fast fling', (tester) async {
      await pumpAppAt(tester, AppRoutes.settings);

      await tester.flingFrom(
        const Offset(300, 600),
        const Offset(-200, 0),
        3000,
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tabPages(tester).pixels, tabPages(tester).maxScrollExtent);
      }
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
    });
  });
}
