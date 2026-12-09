import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/app_brightness.dart';
import 'package:outfit_app/app/shell/floating_tab_bar.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/theme_crossfade.dart';
import 'package:outfit_app/app/widgets/theme_toggle.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/settings/settings_screen.dart';

import '../helpers/fixture_wardrobe.dart';
import '../helpers/test_app.dart';

Future<void> pumpSettings(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpTestApp(tester, items: fixtureWardrobe, outfitSeed: fixtureSeed);
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(FloatingTabBar),
      matching: find.text('Settings'),
    ),
  );
  await tester.pumpAndSettle();
}

final overlay = find.descendant(
  of: find.byType(ThemeCrossfade),
  matching: find.byType(RawImage),
);

Brightness brightness(WidgetTester tester) =>
    CupertinoTheme.brightnessOf(tester.element(find.byType(SettingsScreen)));

ui.Image snapshot(WidgetTester tester) =>
    tester.widget<RawImage>(overlay).image!;

double opacity(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find.ancestor(of: overlay, matching: find.byType(FadeTransition)).first,
    )
    .opacity
    .value;

AppBrightness modes(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)))
        .read(appBrightnessProvider.notifier);

/// Tap, then the frame that snapshots the old look, then the first frame of the new one.
Future<void> toggle(WidgetTester tester) async {
  await tester.tap(find.byType(ThemeToggle));
  await tester.pump();
  await tester.pump();
}

void main() {
  setUp(() => OutfitDeck.nudged = true);

  testWidgets('the whole app crossfades to dark, with the pill left live', (
    tester,
  ) async {
    await pumpSettings(tester);
    expect(overlay, findsNothing);

    await toggle(tester);
    // New look underneath, fully covered by the old one: no flash.
    expect(brightness(tester), Brightness.dark);
    expect(overlay, findsOneWidget);
    expect(opacity(tester), 1);
    final image = snapshot(tester);

    // The pill shows through a hole, so its own animation stays smooth.
    final clip = tester.widget<ClipPath>(
      find.ancestor(of: overlay, matching: find.byType(ClipPath)).first,
    );
    final area = clip.clipper!.getClip(tester.view.physicalSize);
    final pill = tester.getRect(
      find.descendant(
        of: find.byType(ThemeToggle),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(area.contains(pill.center), isFalse);
    expect(area.contains(pill.centerLeft - const Offset(20, 0)), isTrue);

    await tester.pump(AppMotion.themeToggle ~/ 2);
    expect(opacity(tester), inExclusiveRange(0.05, 0.95));
    expect(brightness(tester), Brightness.dark);

    await tester.pumpAndSettle();
    expect(overlay, findsNothing);
    expect(brightness(tester), Brightness.dark);
    expect(image.debugDisposed, isTrue);
  });

  testWidgets(
    'a second toggle mid-fade restarts the fade with a fresh snapshot',
    (tester) async {
      await pumpSettings(tester);
      await toggle(tester);
      await tester.pump(AppMotion.themeToggle ~/ 3);
      final first = snapshot(tester);

      // Taps wait for the fade, but VoiceOver or code can still flip it back.
      modes(tester).setDark(false);
      await tester.pump();
      await tester.pump();
      expect(brightness(tester), Brightness.light);
      expect(overlay, findsOneWidget);
      expect(snapshot(tester), isNot(same(first)));
      expect(first.debugDisposed, isTrue);
      expect(opacity(tester), 1);
      final second = snapshot(tester);

      await tester.pumpAndSettle();
      expect(overlay, findsNothing);
      expect(brightness(tester), Brightness.light);
      expect(second.debugDisposed, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('taps wait until the fade ends', (tester) async {
    await pumpSettings(tester);
    await toggle(tester);

    await tester.pump(AppMotion.themeToggle ~/ 2);
    await tester.tap(find.byType(ThemeToggle), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.dark);

    await tester.tap(find.byType(ThemeToggle));
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.light);
  });

  testWidgets('the status bar keeps the old look until the fade is halfway', (
    tester,
  ) async {
    await pumpSettings(tester);
    Brightness? icons() => SystemChrome.latestStyle?.statusBarIconBrightness;
    expect(icons(), Brightness.dark);

    await toggle(tester);
    await tester.pump();
    expect(icons(), Brightness.dark);
    await tester.pump(AppMotion.themeToggle * 0.4);
    expect(opacity(tester), greaterThan(0.5));
    expect(icons(), Brightness.dark);

    await tester.pump(AppMotion.themeToggle * 0.2);
    await tester.pump();
    expect(opacity(tester), lessThan(0.5));
    expect(icons(), Brightness.light);
    await tester.pumpAndSettle();
    expect(icons(), Brightness.light);
  });

  testWidgets(
    'a toggle undone while waiting for a clean frame changes nothing',
    (tester) async {
      await pumpSettings(tester);
      final content = tester.renderObject(
        find
            .descendant(
              of: find.byType(ThemeCrossfade),
              matching: find.byType(Stack),
            )
            .first,
      );

      // Dirty the app before the snapshot runs, so it waits a frame.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => content.markNeedsPaint(),
      );
      modes(tester).setDark(true);
      await tester.pump();
      modes(tester).setDark(false);
      await tester.pump();
      await tester.pump();
      expect(overlay, findsNothing);
      expect(brightness(tester), Brightness.light);
    },
  );

  testWidgets('Reduce Motion gets a shorter plain crossfade', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpSettings(tester);

    await toggle(tester);
    expect(brightness(tester), Brightness.dark);
    expect(opacity(tester), 1);
    await tester.pump(AppMotion.themeFadeReduced ~/ 2);
    expect(opacity(tester), inExclusiveRange(0.05, 0.95));
    await tester.pump(
      AppMotion.themeFadeReduced ~/ 2 + const Duration(milliseconds: 1),
    );
    await tester.pump();
    expect(overlay, findsNothing);
    expect(brightness(tester), Brightness.dark);
  });

  testWidgets('leaving mid-fade disposes the snapshot', (tester) async {
    await pumpSettings(tester);
    await toggle(tester);
    final image = snapshot(tester);

    await tester.pumpWidget(const SizedBox());
    expect(image.debugDisposed, isTrue);
    expect(tester.takeException(), isNull);
  });
}
