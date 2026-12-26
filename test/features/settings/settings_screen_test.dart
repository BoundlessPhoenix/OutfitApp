import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/debug_details.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/settings/settings_screen.dart';

import '../../helpers/test_app.dart';

const _footer = 'Debug details are on. Tap Version 7 times to turn them off.';

void main() {
  setUp(() => OutfitDeck.nudged = true);

  testWidgets('seven quick taps on Version turn debug details on and off', (
    tester,
  ) async {
    await pumpTestApp(tester, size: const Size(393, 852));
    await openTab(tester, 'Settings');
    bool debug() =>
        ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)))
            .read(debugDetailsProvider);
    Future<void> tapVersion(int times) async {
      for (var i = 0; i < times; i++) {
        await tester.tap(find.text('Version'));
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    await tapVersion(6);
    await tester.pump(const Duration(milliseconds: 600));
    await tapVersion(6);
    expect(debug(), isFalse, reason: 'a pause over 1 s starts the count again');
    expect(find.text(_footer), findsNothing);

    await tapVersion(1);
    expect(debug(), isTrue);
    expect(find.text(_footer), findsOneWidget);

    await tapVersion(7);
    expect(debug(), isFalse);
    expect(find.text(_footer), findsNothing);
  });
}
