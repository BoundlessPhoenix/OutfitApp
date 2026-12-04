import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/app.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/shell/floating_tab_bar.dart';
import 'package:outfit_app/features/outfits/outfits_screen.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/wardrobe/wardrobe_screen.dart';

const pageWidth = 393.0;

Future<void> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(pageWidth, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: OutfitApp()));
  await tester.pumpAndSettle();
}

Finder tabBarItem(String label) => find.descendant(
  of: find.byType(FloatingTabBar),
  matching: find.text(label),
);

Future<void> tapTab(WidgetTester tester, String label) async {
  await tester.tap(tabBarItem(label));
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

bool focusInside(Type screen) {
  var found = false;
  FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
    found = e.widget.runtimeType == screen;
    return !found;
  });
  return found;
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
            await tapTab(tester, tab.label);
          }
          await tapTab(tester, start);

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
  });
}
