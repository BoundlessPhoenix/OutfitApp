import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/debug_details.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/shell/floating_tab_bar.dart';
import 'package:outfit_app/app/shell/tab_shell.dart';
import 'package:outfit_app/app/widgets/theme_toggle.dart';
import 'package:outfit_app/features/outfits/outfits_screen.dart';
import 'package:outfit_app/features/outfits/widgets/occasion_selector.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/saved/saved_screen.dart';
import 'package:outfit_app/features/settings/settings_screen.dart';
import 'package:outfit_app/features/wardrobe/wardrobe_screen.dart';
import 'package:outfit_engine/outfit_engine.dart';

import '../helpers/fixture_wardrobe.dart';
import '../helpers/test_app.dart';

const pageWidth = 393.0;

Future<void> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(pageWidth, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpTestApp(tester, items: fixtureWardrobe);
  await tester.pumpAndSettle();
}

double pagePixels(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(PageView),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position
    .pixels;

int highlighted(WidgetTester tester) =>
    tester.widget<FloatingTabBar>(find.byType(FloatingTabBar)).currentIndex;

Rect highlight(WidgetTester tester) => tester.getRect(
  find
      .descendant(
        of: find.byType(FloatingTabBar),
        matching: find.byType(Positioned),
      )
      .first,
);

bool focusInside(Type screen) {
  var found = false;
  FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
    found = e.widget.runtimeType == screen;
    return !found;
  });
  return found;
}

/// A slow pill drag: moves in small steps, then pauses so the release carries no fling.
Future<void> dragPill(
  WidgetTester tester,
  double dx, {
  Offset? from,
  PointerDeviceKind kind = PointerDeviceKind.touch,
}) async {
  final gesture = await tester.startGesture(
    from ?? highlight(tester).center,
    kind: kind,
  );
  const steps = 10;
  var time = Duration.zero;
  for (var i = 0; i < steps; i++) {
    time += const Duration(milliseconds: 16);
    await gesture.moveBy(Offset(dx / steps, 0), timeStamp: time);
    await tester.pump();
  }
  time += const Duration(milliseconds: 400);
  await gesture.moveBy(const Offset(0.01, 0), timeStamp: time);
  await gesture.up(timeStamp: time);
}

/// Eases the pill back half a slot, then flicks it 0.9 on: it ends nearer the start tab, so only the fling reaches the next.
Future<void> flingPill(WidgetTester tester) async {
  final slot = highlight(tester).width;
  await tester.flingFrom(
    highlight(tester).center,
    Offset(0.9 * slot, 0),
    1000,
    initialOffset: Offset(-0.5 * slot, 0),
  );
}

void reduceMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(reduceMotion: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

void main() {
  setUp(() => OutfitDeck.nudged = true);

  group('keyboard', () {
    final keys = <(LogicalKeyboardKey, bool)>[
      (LogicalKeyboardKey.arrowRight, false),
      (LogicalKeyboardKey.arrowRight, false),
      (LogicalKeyboardKey.arrowDown, false),
      (LogicalKeyboardKey.arrowLeft, false),
      (LogicalKeyboardKey.arrowUp, false),
      (LogicalKeyboardKey.arrowRight, true),
      (LogicalKeyboardKey.arrowLeft, true),
      (LogicalKeyboardKey.pageDown, false),
      (LogicalKeyboardKey.pageUp, false),
      (LogicalKeyboardKey.home, false),
      (LogicalKeyboardKey.end, false),
      for (var i = 0; i < 6; i++) (LogicalKeyboardKey.tab, false),
      (LogicalKeyboardKey.arrowRight, false),
    ];

    for (final (start, screen, index) in [
      ('Outfits', OutfitsScreen, 0),
      ('Wardrobe', WardrobeScreen, 1),
    ]) {
      testWidgets(
        'arrow, page, Home/End and Tab keys never change tabs from $start',
        (tester) async {
          await pumpApp(tester);
          // Visit every tab so their pages stay alive offscreen.
          for (final tab in appTabs) {
            await openTab(tester, tab.label);
          }
          await openTab(tester, start);

          for (final (key, control) in keys) {
            if (control) {
              await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
            }
            await tester.sendKeyEvent(key);
            if (control) {
              await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
            }
            final reason = '${control ? 'Ctrl+' : ''}${key.keyLabel}';
            // Not even a nudge that springs back.
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 50));
            expect(pagePixels(tester), index * pageWidth, reason: reason);
            await tester.pumpAndSettle();
            expect(pagePixels(tester), index * pageWidth, reason: reason);
            expect(highlighted(tester), index, reason: reason);
            expect(find.byType(screen), findsOneWidget, reason: reason);
          }
          // Tab still moves keyboard focus, within the current page.
          expect(focusInside(screen), isTrue);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.windows),
      );
    }

    for (final (start, screen, landmarks) in [
      (
        'Outfits',
        OutfitsScreen,
        [find.text(Occasion.everyday.label), find.byType(OutfitCard)],
      ),
      ('Wardrobe', WardrobeScreen, [find.text('Add a Piece')]),
      ('Settings', SettingsScreen, [find.byType(ThemeToggle)]),
    ]) {
      testWidgets(
        'arrow keys, with any modifiers, do nothing on $start',
        (tester) async {
          await pumpApp(tester);
          for (final tab in appTabs) {
            await openTab(tester, tab.label);
          }
          await openTab(tester, start);
          final index = appTabs.indexWhere((t) => t.label == start);
          final scrollables = find.descendant(
            of: find.byType(screen),
            matching: find.byType(Scrollable),
          );
          List<double> scrolls() => [
            for (final s in tester.stateList<ScrollableState>(scrollables))
              s.position.pixels,
          ];
          List<Rect> places() => [
            for (final f in landmarks) tester.getRect(f.first),
          ];
          final focus = FocusManager.instance.primaryFocus;
          final scrolled = scrolls();
          final placed = places();

          const modifiers = [
            <LogicalKeyboardKey>[],
            [LogicalKeyboardKey.controlLeft],
            [LogicalKeyboardKey.altLeft],
            [LogicalKeyboardKey.shiftLeft],
            [LogicalKeyboardKey.metaLeft],
            [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.shiftLeft],
            [LogicalKeyboardKey.altLeft, LogicalKeyboardKey.shiftLeft],
          ];
          for (final held in modifiers) {
            for (final key in [
              LogicalKeyboardKey.arrowDown,
              LogicalKeyboardKey.arrowRight,
              LogicalKeyboardKey.arrowUp,
              LogicalKeyboardKey.arrowLeft,
            ]) {
              for (final m in held) {
                await tester.sendKeyDownEvent(m);
              }
              await tester.sendKeyEvent(key);
              for (final m in held.reversed) {
                await tester.sendKeyUpEvent(m);
              }
              final reason = [
                for (final m in held) m.keyLabel,
                key.keyLabel,
              ].join('+');
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 50));
              expect(pagePixels(tester), index * pageWidth, reason: reason);
              await tester.pumpAndSettle();
              expect(
                FocusManager.instance.primaryFocus,
                same(focus),
                reason: reason,
              );
              expect(pagePixels(tester), index * pageWidth, reason: reason);
              expect(highlighted(tester), index, reason: reason);
              expect(scrolls(), scrolled, reason: reason);
              expect(places(), placed, reason: reason);
            }
          }
          // Nothing took keyboard focus, so no focus highlight shows.
          expect(focusInside(screen), isFalse);
        },
        variant: const TargetPlatformVariant({
          TargetPlatform.windows,
          TargetPlatform.iOS,
        }),
      );
    }

    for (final (start, screen, debug) in [
      ('Outfits', OutfitsScreen, false),
      ('Outfits', OutfitsScreen, true),
      ('Wardrobe', WardrobeScreen, false),
    ]) {
      testWidgets(
        'after Tab focuses a button on $start'
        '${debug ? ' beside the Score pill' : ''}, arrows keep it there',
        (tester) async {
          await pumpApp(tester);
          await openTab(tester, start);
          if (debug) {
            ProviderScope.containerOf(tester.element(find.byType(screen)))
                .read(debugDetailsProvider.notifier)
                .toggle();
            await tester.pumpAndSettle();
            expect(find.byType(ScorePill), findsOneWidget);
          }
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          expect(focusInside(screen), isTrue);
          final focus = FocusManager.instance.primaryFocus;

          for (final key in [
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.arrowUp,
            LogicalKeyboardKey.arrowLeft,
            LogicalKeyboardKey.arrowRight,
          ]) {
            await tester.sendKeyEvent(key);
            await tester.pumpAndSettle();
            expect(
              FocusManager.instance.primaryFocus,
              same(focus),
              reason: key.keyLabel,
            );
          }
        },
        variant: const TargetPlatformVariant({
          TargetPlatform.windows,
          TargetPlatform.iOS,
        }),
      );
    }

    testWidgets('Page Down still scrolls a page that can scroll', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester);
      tester.view.physicalSize = const Size(pageWidth, 600);
      await openTab(tester, 'Wardrobe');
      final wardrobe = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(WardrobeScreen),
          matching: find.byType(Scrollable),
        ),
      );
      expect(wardrobe.position.maxScrollExtent, greaterThan(0));

      // Focus "Add a Piece", then start from the top.
      for (var i = 0; i < 6 && !focusInside(WardrobeScreen); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      expect(focusInside(WardrobeScreen), isTrue);
      wardrobe.position.jumpTo(0);
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(wardrobe.position.pixels, greaterThan(0));
      expect(pagePixels(tester), pageWidth);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  });

  group('tapping a tab jumps to it', () {
    for (final (label, index) in [('Wardrobe', 1), ('Settings', 3)]) {
      testWidgets('with no slide through the tabs between ($label)', (
        tester,
      ) async {
        await pumpApp(tester);

        await tester.tap(tabBarItem(label));
        await tester.pump();
        expect(pagePixels(tester), index * pageWidth);
        expect(highlighted(tester), index);
        await tester.pump(const Duration(milliseconds: 16));
        expect(pagePixels(tester), index * pageWidth);
        await tester.pumpAndSettle();
        expect(pagePixels(tester), index * pageWidth);
      });
    }

    testWidgets('while the highlight hops quickly across', (tester) async {
      await pumpApp(tester);
      final outfits = tester.getCenter(tabBarItem('Outfits')).dx;
      final settings = tester.getCenter(tabBarItem('Settings')).dx;

      await tester.tap(tabBarItem('Settings'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final mid = highlight(tester).center.dx;
      expect(mid, greaterThan(outfits + 10));
      expect(mid, lessThan(settings - 10));

      await tester.pumpAndSettle();
      expect(highlight(tester).center.dx, closeTo(settings, 1));
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('a second tap mid-hop carries on from the drawn highlight', (
      tester,
    ) async {
      await pumpApp(tester);
      final saved = highlight(tester).left + highlight(tester).width * 2;

      await tester.tap(tabBarItem('Settings'));
      await tester.pump();
      // Mid-hop, just past Saved.
      while (highlight(tester).left < saved + 0.2 * highlight(tester).width) {
        await tester.pump(const Duration(milliseconds: 4));
      }
      var last = highlight(tester).left;
      expect(last - saved, lessThan(highlight(tester).width / 2));

      await tester.tap(tabBarItem('Saved'));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final now = highlight(tester).left;
        // Glides onto Saved without jumping back past it.
        expect((now - last).abs(), lessThan(0.2 * highlight(tester).width));
        expect(now, greaterThanOrEqualTo(saved - 0.01));
        last = now;
      }
      await tester.pumpAndSettle();
      expect(highlight(tester).left, closeTo(saved, 0.5));
      expect(find.byType(SavedScreen), findsOneWidget);
    });

    testWidgets('router changes (deep links, goBranch) jump too', (
      tester,
    ) async {
      await pumpApp(tester);

      GoRouter.of(tester.element(find.byType(TabShell))).go(AppRoutes.saved);
      await tester.pump();
      expect(pagePixels(tester), 2 * pageWidth);
      await tester.pumpAndSettle();
      expect(find.byType(SavedScreen), findsOneWidget);
      expect(highlighted(tester), 2);
    });
  });

  group('dragging the highlight', () {
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets('moves the pages one page per tab slot (${kind.name})', (
        tester,
      ) async {
        await pumpApp(tester);
        final slot = highlight(tester).width;
        final start = highlight(tester).center;

        final gesture = await tester.startGesture(start, kind: kind);
        for (var i = 0; i < 6; i++) {
          await gesture.moveBy(Offset(slot / 4, 0));
          await tester.pump();
        }
        expect(pagePixels(tester), closeTo(1.5 * pageWidth, 0.5));
        expect(highlight(tester).center.dx, closeTo(start.dx + 1.5 * slot, 1));

        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byType(OutfitsScreen), findsNothing);
        expect(pagePixels(tester) % pageWidth, 0);
        expect(highlighted(tester), (pagePixels(tester) / pageWidth).round());
      });
    }

    testWidgets(
      'a slow release snaps to the nearest tab and syncs the router',
      (tester) async {
        await pumpApp(tester);
        final slot = highlight(tester).width;

        await dragPill(tester, 1.3 * slot);
        await tester.pumpAndSettle();
        expect(find.byType(WardrobeScreen), findsOneWidget);
        expect(pagePixels(tester), pageWidth);
        expect(highlighted(tester), 1);

        await dragPill(tester, -0.3 * slot);
        await tester.pumpAndSettle();
        expect(find.byType(WardrobeScreen), findsOneWidget);
        expect(pagePixels(tester), pageWidth);

        // The router followed: tapping Outfits still works from here.
        await openTab(tester, 'Outfits');
        expect(find.byType(OutfitsScreen), findsOneWidget);
      },
    );

    testWidgets('a fling moves on to the next tab', (tester) async {
      await pumpApp(tester);
      await openTab(tester, 'Wardrobe');

      await flingPill(tester);
      await tester.pumpAndSettle();
      expect(find.byType(SavedScreen), findsOneWidget);
      expect(highlighted(tester), 2);
    });

    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets('a hard flick moves just one tab (${kind.name})', (
        tester,
      ) async {
        await pumpApp(tester);
        await openTab(tester, 'Wardrobe');
        final slot = highlight(tester).width;

        await tester.flingFrom(
          highlight(tester).center,
          Offset(0.6 * slot, 0),
          6000,
          deviceKind: kind,
        );
        var peak = 0.0;
        for (var i = 0; i < 120; i++) {
          await tester.pump(const Duration(milliseconds: 8));
          if (pagePixels(tester) > peak) peak = pagePixels(tester);
        }
        await tester.pumpAndSettle();
        expect(peak / pageWidth, lessThanOrEqualTo(2.1));
        expect(pagePixels(tester), 2 * pageWidth);
        expect(find.byType(SavedScreen), findsOneWidget);
      });
    }

    testWidgets('a wobbly mouse click on the current tab stays a tap', (
      tester,
    ) async {
      await pumpApp(tester);
      await openTab(tester, 'Wardrobe');
      final router = GoRouter.of(tester.element(find.byType(TabShell)));
      unawaited(router.push(AppRoutes.wardrobe));
      await tester.pumpAndSettle();
      final wardrobes = find.byType(WardrobeScreen, skipOffstage: false);
      expect(wardrobes, findsNWidgets(2));

      final mouse = await tester.startGesture(
        highlight(tester).center,
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveBy(const Offset(3, 0));
      await tester.pump();
      await mouse.moveBy(const Offset(4, 0));
      await tester.pump();
      expect(pagePixels(tester), pageWidth);
      await mouse.up();
      await tester.pumpAndSettle();

      // The tap returned Wardrobe to its root.
      expect(pagePixels(tester), pageWidth);
      expect(wardrobes, findsOneWidget);
    });

    testWidgets('stops at the first and last tab', (tester) async {
      await pumpApp(tester);
      final slot = highlight(tester).width;

      final gesture = await tester.startGesture(highlight(tester).center);
      await gesture.moveBy(Offset(-slot / 2, 0));
      await gesture.moveBy(Offset(-slot / 2, 0));
      await tester.pump();
      expect(pagePixels(tester), 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byType(OutfitsScreen), findsOneWidget);

      await openTab(tester, 'Settings');
      await dragPill(tester, slot * 2);
      await tester.pumpAndSettle();
      expect(pagePixels(tester), 3 * pageWidth);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('a drag that starts on another tab is ignored', (tester) async {
      await pumpApp(tester);
      final slot = highlight(tester).width;

      await dragPill(
        tester,
        -slot,
        from: tester.getCenter(tabBarItem('Saved')),
      );
      await tester.pumpAndSettle();
      expect(pagePixels(tester), 0);
      expect(find.byType(OutfitsScreen), findsOneWidget);
    });

    testWidgets('a mouse click that wobbles a few pixels still changes tabs', (
      tester,
    ) async {
      await pumpApp(tester);
      final mouse = await tester.startGesture(
        tester.getCenter(tabBarItem('Saved')),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveBy(const Offset(4, 0));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(find.byType(SavedScreen), findsOneWidget);
    });

    testWidgets('with Reduce Motion the release snaps without animating', (
      tester,
    ) async {
      reduceMotion(tester);
      await pumpApp(tester);
      final slot = highlight(tester).width;

      await dragPill(tester, 0.7 * slot);
      await tester.pump();
      expect(pagePixels(tester), pageWidth);
      await tester.pump();
      expect(find.byType(WardrobeScreen), findsOneWidget);
      expect(highlighted(tester), 1);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('with Reduce Motion a fling still picks the next tab', (
      tester,
    ) async {
      reduceMotion(tester);
      await pumpApp(tester);
      await openTab(tester, 'Wardrobe');

      await flingPill(tester);
      await tester.pump();
      expect(pagePixels(tester), 2 * pageWidth);
      await tester.pumpAndSettle();
      expect(find.byType(SavedScreen), findsOneWidget);
    });
  });
}
