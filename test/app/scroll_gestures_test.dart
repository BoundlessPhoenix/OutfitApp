import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/hold_safe_scroll_controller.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/shell/tab_shell.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/outfits/outfits_screen.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/saved/saved_screen.dart';
import 'package:outfit_app/features/settings/settings_screen.dart';
import 'package:outfit_app/features/wardrobe/wardrobe_screen.dart';

import '../helpers/fixture_wardrobe.dart';
import '../helpers/test_app.dart';

Future<void> pumpAppAt(
  WidgetTester tester,
  String route, {
  Size size = const Size(393, 852),
  List<ClothingItem>? items,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpTestApp(
    tester,
    items: items ?? fixtureWardrobe,
    outfitSeed: fixtureSeed,
  );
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

ScrollPosition pageScroll(WidgetTester tester, Type screen) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(screen),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

/// Overscrolls a large-title page and stops while it springs back through the title's snap zone.
Future<void> pullUpAndRelease(
  WidgetTester tester,
  ScrollPosition Function() position, {
  PointerDeviceKind kind = PointerDeviceKind.touch,
}) async {
  final gesture = await tester.startGesture(const Offset(200, 400), kind: kind);
  await gesture.moveBy(const Offset(0, -30));
  await gesture.moveBy(const Offset(0, -30));
  await gesture.up();
  for (var i = 0; i < 60 && position().pixels > 20; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(position().pixels, inExclusiveRange(0, 26));
  expect(position().isScrollingNotifier.value, isTrue);
}

Widget largeTitlePage({ScrollController? controller}) => CupertinoApp(
  home: CupertinoPageScaffold(
    child: GestureDetector(
      onHorizontalDragUpdate: (_) {},
      child: CustomScrollView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: const [
          CupertinoSliverNavigationBar(largeTitle: Text('Title')),
          SliverFillRemaining(hasScrollBody: false, child: SizedBox()),
        ],
      ),
    ),
  ),
);

/// Fits on one screen even grouped by category.
final shortWardrobe = fixtureWardrobe.take(3).toList();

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

  group('pressing a large-title page while it springs back', () {
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets('then swiping tabs keeps scrolling working (${kind.name})', (
        tester,
      ) async {
        // A short wardrobe, so the grid fits and the pull springs back.
        await pumpAppAt(tester, AppRoutes.wardrobe, items: shortWardrobe);
        ScrollPosition wardrobe() => pageScroll(tester, WardrobeScreen);

        await pullUpAndRelease(tester, wardrobe, kind: kind);
        await tester.dragFrom(
          const Offset(320, 400),
          const Offset(-250, 0),
          kind: kind,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(SavedScreen), findsOneWidget);

        await goTo(tester, AppRoutes.wardrobe);
        await pullUpAndRelease(tester, wardrobe, kind: kind);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(wardrobe().pixels, 0);
      });

      testWidgets('then tapping it twice raises no assertion (${kind.name})', (
        tester,
      ) async {
        // A short wardrobe, so the grid fits and the pull springs back.
        await pumpAppAt(tester, AppRoutes.wardrobe, items: shortWardrobe);

        await pullUpAndRelease(
          tester,
          () => pageScroll(tester, WardrobeScreen),
          kind: kind,
        );
        await tester.tapAt(const Offset(200, 400), kind: kind);
        await tester.pump();
        await tester.tapAt(const Offset(200, 400), kind: kind);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a hold-safe controller avoids the dead-hold assertion', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = HoldSafeScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(largeTitlePage(controller: controller));

      await pullUpAndRelease(tester, () => controller.position);
      await tester.dragFrom(const Offset(320, 400), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    // When this fails, the framework is fixed and HoldSafeScrollController can go.
    testWidgets('upstream bug: a stock controller still keeps a dead hold', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(largeTitlePage());

      await pullUpAndRelease(
        tester,
        () => tester.state<ScrollableState>(find.byType(Scrollable)).position,
      );
      await tester.dragFrom(const Offset(320, 400), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isA<AssertionError>().having(
          (e) => e.toString(),
          'description',
          contains("'_hold == null'"),
        ),
      );
    });
  });

  testWidgets('a status-bar tap still scrolls a tab page to the top', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 47);
    await pumpAppAt(tester, AppRoutes.settings, size: const Size(393, 400));
    ScrollPosition settings() => pageScroll(tester, SettingsScreen);
    expect(settings().maxScrollExtent, greaterThan(100));

    await tester.dragFrom(const Offset(200, 300), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(settings().pixels, greaterThan(0));

    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.statusBar.name,
      SystemChannels.statusBar.codec.encodeMethodCall(
        const MethodCall('handleScrollToTop'),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(settings().pixels, 0);
  });
}
