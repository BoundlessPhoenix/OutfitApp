import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/app.dart';
import 'package:outfit_app/features/home/home_screen.dart';

void main() {
  testWidgets('app boots to the placeholder home screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: OutfitApp()));
    await tester.pumpAndSettle();

    expect(find.byType(CupertinoApp), findsOneWidget);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('OutfitApp'), findsOneWidget);
    expect(find.text('Nothing here yet.'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('app follows the system ${brightness.name} mode', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await tester.pumpWidget(const ProviderScope(child: OutfitApp()));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(HomeScreen));
      expect(CupertinoTheme.brightnessOf(context), brightness);
    });
  }
}
