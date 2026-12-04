import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/app.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/features/outfits/outfits_screen.dart';
import 'package:outfit_app/features/outfits/sample_outfits.dart';
import 'package:outfit_app/features/saved/saved_screen.dart';
import 'package:outfit_app/features/settings/settings_screen.dart';
import 'package:outfit_app/features/wardrobe/wardrobe_screen.dart';

Future<void> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: OutfitApp()));
  await tester.pumpAndSettle();
}

Finder tabBarItem(String label) => find.descendant(
  of: find.byType(CupertinoTabBar),
  matching: find.text(label),
);

void main() {
  testWidgets('app boots to the Outfits tab with a bottom tab bar', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.byType(OutfitsScreen), findsOneWidget);
    expect(find.byType(CupertinoTabBar), findsOneWidget);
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
    final interview = sampleOccasions.firstWhere(
      (o) => o.label == 'Job interview',
    );
    final pieceName = interview.outfits.first.pieces.first.name;

    await tester.tap(find.text(interview.label));
    await tester.pumpAndSettle();
    expect(find.text(pieceName), findsOneWidget);

    await tester.tap(tabBarItem('Wardrobe'));
    await tester.pumpAndSettle();
    await tester.tap(tabBarItem('Outfits'));
    await tester.pumpAndSettle();

    expect(find.text(pieceName), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('app follows the system ${brightness.name} mode', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await pumpApp(tester);

      final context = tester.element(find.byType(OutfitsScreen));
      expect(CupertinoTheme.brightnessOf(context), brightness);
      expect(tester.takeException(), isNull);
    });
  }
}
