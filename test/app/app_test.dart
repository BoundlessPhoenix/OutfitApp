import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/shell/floating_tab_bar.dart';
import 'package:outfit_app/app/widgets/add_piece_button.dart';
import 'package:outfit_app/app/widgets/theme_toggle.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/outfits/occasions.dart';
import 'package:outfit_app/features/outfits/outfits_screen.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/saved/saved_screen.dart';
import 'package:outfit_app/features/settings/settings_screen.dart';
import 'package:outfit_app/features/wardrobe/wardrobe_screen.dart';

import '../helpers/fixture_wardrobe.dart';
import '../helpers/test_app.dart';

Future<void> pumpApp(WidgetTester tester, {List<ClothingItem>? items}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpTestApp(
    tester,
    items: items ?? fixtureWardrobe,
    outfitSeed: fixtureSeed,
  );
  await tester.pumpAndSettle();
}

Finder tabBarItem(String label) => find.descendant(
  of: find.byType(FloatingTabBar),
  matching: find.text(label),
);

void main() {
  setUp(() => OutfitDeck.nudged = true);

  testWidgets('app boots to the Outfits tab with a bottom tab bar', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.byType(OutfitsScreen), findsOneWidget);
    expect(find.byType(FloatingTabBar), findsOneWidget);
    for (final tab in appTabs) {
      expect(tabBarItem(tab.label), findsOneWidget);
    }
  });

  testWidgets('tapping each tab shows its screen', (tester) async {
    await pumpApp(tester);

    final screens = {
      'Wardrobe': WardrobeScreen,
      'Saved': SavedScreen,
      'Settings': SettingsScreen,
      'Outfits': OutfitsScreen,
    };
    for (final MapEntry(key: label, value: type) in screens.entries) {
      await tester.tap(tabBarItem(label));
      await tester.pumpAndSettle();
      expect(find.byType(type), findsOneWidget, reason: label);
    }
  });

  for (final scale in [2.0, 3.0]) {
    testWidgets('every tab lays out at ${scale}x text without overflow', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester);

      for (final tab in [...appTabs.skip(1), appTabs.first]) {
        await tester.tap(tabBarItem(tab.label));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab.label);
      }
    });
  }

  testWidgets('each tab keeps its state when switching away and back', (
    tester,
  ) async {
    await pumpApp(tester);
    final interview = occasions.firstWhere((o) => o.label == 'Job Interview');

    await tester.tap(find.text(occasions.first.label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(interview.label));
    await tester.pumpAndSettle();
    expect(find.text(interview.label), findsOneWidget);

    await tester.tap(tabBarItem('Wardrobe'));
    await tester.pumpAndSettle();
    await tester.tap(tabBarItem('Outfits'));
    await tester.pumpAndSettle();

    expect(find.text(interview.label), findsOneWidget);
  });

  for (final platform in Brightness.values) {
    testWidgets('app boots light when the phone is ${platform.name}', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = platform;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await pumpApp(tester);

      final context = tester.element(find.byType(OutfitsScreen));
      expect(CupertinoTheme.brightnessOf(context), Brightness.light);
    });
  }

  testWidgets('the dark mode pill switches the whole app and back', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(tabBarItem('Settings'));
    await tester.pumpAndSettle();
    Brightness brightness() => CupertinoTheme.brightnessOf(
      tester.element(find.byType(SettingsScreen)),
    );
    Matcher pill({required bool on}) => isSemantics(
      label: 'Dark Mode',
      hasToggledState: true,
      isToggled: on,
      hasTapAction: true,
    );
    final semantics = tester.ensureSemantics();

    expect(brightness(), Brightness.light);
    expect(tester.getSemantics(find.byType(ThemeToggle)), pill(on: false));

    await tester.tap(find.byType(ThemeToggle));
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.dark);
    expect(tester.getSemantics(find.byType(ThemeToggle)), pill(on: true));
    expect(find.byType(SettingsScreen), findsOneWidget);

    await tester.tap(find.byType(ThemeToggle));
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.light);
    semantics.dispose();
  });

  testWidgets('dragging the pill toggles it instead of changing tabs', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(tabBarItem('Settings'));
    await tester.pumpAndSettle();

    final pill = tester.getRect(find.byType(ThemeToggle));
    await tester.dragFrom(
      pill.centerLeft + const Offset(14, 0),
      const Offset(60, 0),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(
      CupertinoTheme.brightnessOf(tester.element(find.byType(SettingsScreen))),
      Brightness.dark,
    );
  });

  testWidgets('Wardrobe has "Add a Piece" but no nav-bar plus', (tester) async {
    // Empty, so the grid's own plus tile isn't there to confuse the check.
    await pumpApp(tester, items: const []);
    await tester.tap(tabBarItem('Wardrobe'));
    await tester.pumpAndSettle();

    expect(find.text('Add a Piece'), findsOneWidget);
    // The only plus is the one on the Add a Piece button itself.
    expect(find.byIcon(CupertinoIcons.add), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AddPieceButton),
        matching: find.byIcon(CupertinoIcons.add),
      ),
      findsOneWidget,
    );
  });

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('swiping moves between adjacent tabs (${kind.name})', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(tabBarItem('Wardrobe'));
      await tester.pumpAndSettle();
      int highlighted() => tester
          .widget<FloatingTabBar>(find.byType(FloatingTabBar))
          .currentIndex;

      await tester.dragFrom(
        const Offset(320, 300),
        const Offset(-250, 0),
        kind: kind,
      );
      await tester.pumpAndSettle();
      expect(find.byType(SavedScreen), findsOneWidget);
      expect(find.byType(WardrobeScreen), findsNothing);
      expect(highlighted(), 2);

      await tester.dragFrom(
        const Offset(80, 300),
        const Offset(250, 0),
        kind: kind,
      );
      await tester.pumpAndSettle();
      expect(find.byType(WardrobeScreen), findsOneWidget);
      expect(highlighted(), 1);
    });
  }

  testWidgets('tapping a far tab after swiping lands on it', (tester) async {
    await pumpApp(tester);
    await tester.tap(tabBarItem('Settings'));
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(80, 600), const Offset(250, 0));
    await tester.pumpAndSettle();
    expect(find.byType(SavedScreen), findsOneWidget);

    await tester.tap(tabBarItem('Outfits'));
    await tester.pumpAndSettle();
    expect(find.byType(OutfitsScreen), findsOneWidget);

    await tester.tap(tabBarItem('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });
  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets(
      'dragging the outfit card swipes it, not the tab (${kind.name})',
      (tester) async {
        await pumpApp(tester);
        final card = find.byType(OutfitCard);
        int highlighted() => tester
            .widget<FloatingTabBar>(find.byType(FloatingTabBar))
            .currentIndex;
        List<String> shown() => tester.widget<OutfitCard>(card).outfit.ids;
        Finder onDeck(String text) => find.descendant(
          of: find.byType(OutfitsScreen),
          matching: find.text(text),
        );
        expect(shown(), fixtureIdea(0));

        final save = await tester.startGesture(
          tester.getCenter(card),
          kind: kind,
        );
        await save.moveBy(const Offset(30, 0));
        await save.moveBy(const Offset(170, 0));
        await tester.pump();
        expect(onDeck('Save'), findsOneWidget);
        await save.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(onDeck('Saved'), findsOneWidget);
        await tester.pumpAndSettle();
        expect(shown(), fixtureIdea(1));
        expect(find.byType(OutfitsScreen), findsOneWidget);
        expect(find.byType(WardrobeScreen), findsNothing);
        expect(highlighted(), 0);

        await tester.dragFrom(
          tester.getCenter(card),
          const Offset(-250, 0),
          kind: kind,
        );
        await tester.pumpAndSettle();
        expect(shown(), fixtureIdea(2));
        expect(onDeck('Saved'), findsNothing);
        expect(find.byType(WardrobeScreen), findsNothing);
        expect(highlighted(), 0);

        final above = tester.getRect(card).topCenter - const Offset(0, 70);
        await tester.dragFrom(above, const Offset(-250, 0), kind: kind);
        await tester.pumpAndSettle();
        expect(find.byType(WardrobeScreen), findsOneWidget);
        expect(highlighted(), 1);
      },
    );
  }

  testWidgets('a sideways wheel scroll changes the tab and the router', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(tabBarItem('Wardrobe'));
    await tester.pumpAndSettle();

    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(const Offset(200, 300)));
    await tester.sendEventToBinding(pointer.scroll(const Offset(300, 0)));
    await tester.pumpAndSettle();

    expect(find.byType(SavedScreen), findsOneWidget);
    expect(find.byType(WardrobeScreen), findsNothing);
    expect(
      tester.widget<FloatingTabBar>(find.byType(FloatingTabBar)).currentIndex,
      2,
    );

    await tester.tap(tabBarItem('Outfits'));
    await tester.pumpAndSettle();
    expect(find.byType(OutfitsScreen), findsOneWidget);
  });

  testWidgets('with Reduce Motion, tab taps jump straight to the tab', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester);

    await tester.tap(tabBarItem('Settings'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(OutfitsScreen), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  group('floating tab bar', () {
    Rect highlight(WidgetTester tester) => tester.getRect(
      find
          .descendant(
            of: find.byType(FloatingTabBar),
            matching: find.byType(Positioned),
          )
          .first,
    );

    testWidgets('floats inset from the edges and keeps content clear', (
      tester,
    ) async {
      await pumpApp(tester);
      final bar = tester.getRect(find.byType(FloatingTabBar));
      final capsule = tester.getRect(
        find
            .descendant(
              of: find.byType(FloatingTabBar),
              matching: find.byType(ClipRRect),
            )
            .first,
      );
      expect(capsule.left, greaterThan(0));
      expect(capsule.right, lessThan(393));
      expect(capsule.bottom, lessThan(852));
      expect(bar.bottom, 852);

      final card = tester.getRect(find.byType(OutfitCard));
      expect(card.bottom, lessThanOrEqualTo(capsule.top));
    });

    testWidgets('the highlight follows the page mid-swipe', (tester) async {
      await pumpApp(tester);
      await tester.tap(tabBarItem('Wardrobe'));
      await tester.pumpAndSettle();
      final wardrobe = highlight(tester);
      expect(
        wardrobe.center.dx,
        closeTo(tester.getCenter(tabBarItem('Wardrobe')).dx, 1),
      );

      final gesture = await tester.startGesture(const Offset(320, 300));
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.moveBy(const Offset(-230, 0));
      await tester.pump();
      final mid = highlight(tester).center.dx;
      expect(mid, greaterThan(wardrobe.center.dx + 10));
      expect(mid, lessThan(tester.getCenter(tabBarItem('Saved')).dx - 10));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byType(SavedScreen), findsOneWidget);
      expect(
        highlight(tester).center.dx,
        closeTo(tester.getCenter(tabBarItem('Saved')).dx, 1),
      );
    });

    testWidgets(
      'with Reduce Motion the highlight stays on a whole tab mid-swipe',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(reduceMotion: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await pumpApp(tester);
        await tester.tap(tabBarItem('Wardrobe'));
        await tester.pumpAndSettle();

        final gesture = await tester.startGesture(const Offset(320, 300));
        await gesture.moveBy(const Offset(-20, 0));
        await gesture.moveBy(const Offset(-100, 0));
        await tester.pump();
        expect(
          highlight(tester).center.dx,
          closeTo(tester.getCenter(tabBarItem('Wardrobe')).dx, 1),
        );

        await gesture.up();
        await tester.pumpAndSettle();
      },
    );

    testWidgets('VoiceOver reads each tab with its selected state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester);
      Matcher tab(String label, {required bool selected}) => isSemantics(
        label: label,
        isButton: true,
        hasSelectedState: true,
        isSelected: selected,
        hasTapAction: true,
      );

      expect(
        tester.getSemantics(tabBarItem('Outfits')),
        tab('Outfits', selected: true),
      );
      expect(
        tester.getSemantics(tabBarItem('Saved')),
        tab('Saved', selected: false),
      );

      await tester.tap(tabBarItem('Saved'));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(tabBarItem('Saved')),
        tab('Saved', selected: true),
      );
      handle.dispose();
    });

    testWidgets('tapping the current tab again stays on it', (tester) async {
      await pumpApp(tester);
      await tester.tap(tabBarItem('Wardrobe'));
      await tester.pumpAndSettle();
      await tester.tap(tabBarItem('Wardrobe'));
      await tester.pumpAndSettle();
      expect(find.byType(WardrobeScreen), findsOneWidget);
    });

    testWidgets('mouse clicks change tabs', (tester) async {
      await pumpApp(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(tabBarItem('Saved')));
      await mouse.down(tester.getCenter(tabBarItem('Saved')));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(find.byType(SavedScreen), findsOneWidget);
    });
  });

  group('Settings look row', () {
    testWidgets('names the current mode: Light Mode, then Dark Mode', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(tabBarItem('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Light Mode'), findsOneWidget);
      expect(find.text('Dark Mode'), findsNothing);

      await tester.tap(find.byType(ThemeToggle));
      await tester.pumpAndSettle();
      expect(find.text('Dark Mode'), findsOneWidget);
      expect(find.text('Light Mode'), findsNothing);
    });

    testWidgets('swaps the label instantly under Reduce Motion', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpApp(tester);
      await tester.tap(tabBarItem('Settings'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(ThemeToggle));
      await tester.pump();
      await tester.pump();
      expect(find.text('Dark Mode'), findsOneWidget);
      expect(find.text('Light Mode'), findsNothing);
    });
  });
}
