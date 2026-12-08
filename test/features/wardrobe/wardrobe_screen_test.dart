import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/app_brightness.dart';
import 'package:outfit_app/app/shell/floating_tab_bar.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/wardrobe/piece_detail_screen.dart';
import 'package:outfit_app/features/wardrobe/wardrobe_screen.dart';
import 'package:outfit_app/features/wardrobe/widgets/piece_tile.dart';
import 'package:outfit_engine/outfit_engine.dart';

import '../../helpers/test_app.dart';

const _phone = Size(393, 852);

final _wardrobe = [
  testItem('shoes-1', ClothingCategory.shoes),
  testItem('top-old', ClothingCategory.top),
  testItem('top-new', ClothingCategory.top, minute: 5),
  testItem('coat', ClothingCategory.outerwear),
];

Future<TestApp> pumpWardrobe(WidgetTester tester) async {
  final app = await pumpTestApp(tester, size: _phone, items: _wardrobe);
  await tester.tap(
    find.descendant(
      of: find.byType(FloatingTabBar),
      matching: find.text('Wardrobe'),
    ),
  );
  await tester.pumpAndSettle();
  return app;
}

Future<void> openPiece(WidgetTester tester, String id) async {
  await tester.tap(
    find.byWidgetPredicate((w) => w is PieceTile && w.item.id == id),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => OutfitDeck.nudged = true);

  group('grid', () {
    testWidgets('shows Add a Piece first, then pieces in body order', (
      tester,
    ) async {
      await pumpWardrobe(tester);
      final grid = find.byType(SliverGrid);
      final tiles = tester
          .widgetList(
            find.descendant(
              of: grid,
              matching: find.byWidgetPredicate(
                (w) => w is AddPieceTile || w is PieceTile,
              ),
            ),
          )
          .map((w) => w is PieceTile ? w.item.id : 'add')
          .toList();
      expect(tiles, ['add', 'coat', 'top-new', 'top-old', 'shoes-1']);
      expect(find.text('Your wardrobe is empty'), findsNothing);
      expect(find.bySemanticsLabel('Outerwear'), findsOneWidget);
    });

    testWidgets('tapping a piece opens its detail over the tab bar', (
      tester,
    ) async {
      await pumpWardrobe(tester);
      await openPiece(tester, 'coat');
      expect(find.byType(PieceDetailScreen), findsOneWidget);
      expect(find.byType(FloatingTabBar), findsNothing);
      expect(findPieceImage('wardrobe/coat/display.png'), findsOneWidget);

      await tester.tap(find.text('Wardrobe'));
      await tester.pumpAndSettle();
      expect(find.byType(PieceDetailScreen), findsNothing);
      expect(find.byType(FloatingTabBar), findsOneWidget);
    });

    for (final scale in [2.0, 3.0]) {
      testWidgets('lays out at ${scale}x text without overflow', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpWardrobe(tester);
        expect(tester.takeException(), isNull);
        await openPiece(tester, 'coat');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('builds in dark mode', (tester) async {
      await pumpWardrobe(tester);
      ProviderScope.containerOf(tester.element(find.byType(WardrobeScreen)))
          .read(appBrightnessProvider.notifier)
          .setDark(true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await openPiece(tester, 'coat');
      expect(tester.takeException(), isNull);
    });

    testWidgets('tap targets are at least 44 pt', (tester) async {
      await pumpWardrobe(tester);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    });
  });

  group('detail', () {
    testWidgets('changing the category saves it', (tester) async {
      final app = await pumpWardrobe(tester);
      await openPiece(tester, 'coat');
      expect(find.text('Outerwear'), findsWidgets);

      await tester.tap(find.text('Category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dress').last);
      await tester.pumpAndSettle();

      final coat = (await app.items()).firstWhere((i) => i.id == 'coat');
      expect(coat.category, ClothingCategory.dress);
      expect(coat.updatedAt.isAfter(coat.createdAt), isTrue);
      expect(find.text('Dress'), findsWidgets, reason: 'title and row');
    });

    testWidgets('Delete Piece asks first; Cancel keeps the piece', (
      tester,
    ) async {
      final app = await pumpWardrobe(tester);
      await openPiece(tester, 'coat');
      await tester.tap(find.text('Delete Piece'));
      await tester.pumpAndSettle();
      expect(find.text('Delete This Piece?'), findsOneWidget);
      expect(find.text("It's removed from this phone."), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(app.repository.deleted, isEmpty);
      expect(find.byType(PieceDetailScreen), findsOneWidget);
    });

    testWidgets('confirming deletes the piece and returns to the grid', (
      tester,
    ) async {
      final app = await pumpWardrobe(tester);
      await openPiece(tester, 'coat');
      await tester.tap(find.text('Delete Piece'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(app.repository.deleted, ['coat']);
      expect((await app.items()).map((i) => i.id), isNot(contains('coat')));
      expect(find.byType(PieceDetailScreen), findsNothing);
      expect(
        find.byWidgetPredicate((w) => w is PieceTile && w.item.id == 'coat'),
        findsNothing,
      );
    });

    testWidgets(
      'the piece stays drawn while the page slides away after delete',
      (tester) async {
        final app = await pumpWardrobe(tester);
        await openPiece(tester, 'coat');
        await tester.tap(find.text('Delete Piece'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }

        // The row is gone from the database, but the page is mid-slide.
        expect(app.repository.deleted, ['coat']);
        expect((await app.items()).map((i) => i.id), isNot(contains('coat')));
        final detail = find.byType(PieceDetailScreen);
        expect(detail, findsOneWidget);
        expect(
          tester.getTopLeft(detail).dx,
          allOf(greaterThan(0), lessThan(_phone.width)),
        );
        expect(
          find.descendant(of: detail, matching: find.text('Outerwear')),
          findsWidgets,
        );
        expect(findPieceImage('wardrobe/coat/display.png'), findsOneWidget);

        await tester.pumpAndSettle();
        expect(detail, findsNothing);
      },
    );

    testWidgets('a failed delete after leaving is ignored', (tester) async {
      final app = await pumpWardrobe(tester);
      await openPiece(tester, 'coat');
      app.repository.failWith = Exception('locked');
      await tester.tap(find.text('Delete Piece'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(PieceDetailScreen), findsNothing);
      expect(
        find.byWidgetPredicate((w) => w is PieceTile && w.item.id == 'coat'),
        findsOneWidget,
      );
    });

    testWidgets('a failed category change says so and keeps the old one', (
      tester,
    ) async {
      final app = await pumpWardrobe(tester);
      await openPiece(tester, 'coat');
      app.repository.failWith = Exception('locked');
      await tester.tap(find.text('Category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dress').last);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text("Couldn't Change Category"), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      app.repository.failWith = null;
      final coat = (await app.items()).firstWhere((i) => i.id == 'coat');
      expect(coat.category, ClothingCategory.outerwear);
    });

    testWidgets('arrow keys do nothing on the detail screen', (tester) async {
      await pumpWardrobe(tester);
      await openPiece(tester, 'coat');
      for (final key in [
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowDown,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }
      expect(find.byType(PieceDetailScreen), findsOneWidget);
      expect(find.text('Delete This Piece?'), findsNothing);
    });
  });
}
