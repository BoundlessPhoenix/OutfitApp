import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/app_brightness.dart';
import 'package:outfit_app/app/shell/floating_tab_bar.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_sheet.dart';
import 'package:outfit_app/app/widgets/warning_mark.dart';
import 'package:outfit_app/data/saved_outfits_repository.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/wardrobe/piece_detail_screen.dart';
import 'package:outfit_app/features/wardrobe/wardrobe_screen.dart';
import 'package:outfit_app/features/wardrobe/widgets/piece_tile.dart';
import 'package:outfit_engine/outfit_engine.dart';

import '../../helpers/test_app.dart';

const _phone = Size(393, 852);

final _wardrobe = [
  testItem('shoes-1', ClothingCategory.shoes, type: GarmentType.sneakers),
  testItem('top-old', ClothingCategory.top, type: GarmentType.otherTop),
  testItem('top-new', ClothingCategory.top, minute: 5, type: GarmentType.polo),
  testItem('coat', ClothingCategory.outerwear),
];

Finder _marksOn(Finder of) =>
    find.descendant(of: of, matching: find.byType(WarningMark));

Finder _tile(String id) =>
    find.byWidgetPredicate((w) => w is PieceTile && w.item.id == id);

Future<TestApp> pumpWardrobe(
  WidgetTester tester, {
  List<ClothingItem>? items,
  Size size = _phone,
}) async {
  final app = await pumpTestApp(tester, size: size, items: items ?? _wardrobe);
  await openTab(tester, 'Wardrobe');
  return app;
}

Future<void> openPiece(WidgetTester tester, String id) async {
  await tester.ensureVisible(_tile(id));
  await tester.pumpAndSettle();
  await tester.tap(_tile(id));
  await tester.pumpAndSettle();
}

/// Grid tiles top to bottom: 'add' or a piece's id.
List<String> shownTiles(WidgetTester tester) => tester
    .widgetList(
      find.byWidgetPredicate((w) => w is AddPieceTile || w is PieceTile),
    )
    .map((w) => w is PieceTile ? w.item.id : 'add')
    .toList();

Rect tileRect(WidgetTester tester, String id) => tester.getRect(_tile(id));

void main() {
  setUp(() => OutfitDeck.nudged = true);

  group('grid', () {
    testWidgets('shows Add a Piece first, then pieces in body order', (
      tester,
    ) async {
      await pumpWardrobe(tester);
      expect(shownTiles(tester), [
        'add',
        'coat',
        'top-new',
        'top-old',
        'shoes-1',
      ]);
      expect(find.text('Your Wardrobe Is Empty'), findsNothing);
      for (final label in [
        'Outerwear, needs a type',
        'Polo',
        'Top',
        'Sneakers',
      ]) {
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('untyped pieces are marked, explained and flagged on the tab', (
      tester,
    ) async {
      final app = await pumpWardrobe(tester);
      final tab = tabBarItem('Wardrobe');
      expect(_marksOn(_tile('coat')), findsOneWidget);
      expect(_marksOn(_tile('top-new')), findsNothing);
      expect(_marksOn(find.byType(FloatingTabBar)), findsOneWidget);
      expect(
        tester.getSemantics(tab),
        isSemantics(label: 'Wardrobe', value: 'Some pieces need a type'),
      );
      expect(
        find.bySemanticsLabel(
          "Pieces that need a type aren't used in outfits yet. Tap one to choose its type.",
        ),
        findsOneWidget,
      );
      final hint = tester.getRect(find.byType(UntypedHint));
      expect(
        hint.top,
        greaterThanOrEqualTo(tester.getRect(find.byType(AddPieceTile)).bottom),
      );
      expect(hint.bottom, lessThan(tileRect(tester, 'coat').top));

      await app.repository.updateType('coat', GarmentType.woolCoat);
      await tester.pumpAndSettle();
      expect(find.byType(WarningMark), findsNothing);
      expect(find.byType(UntypedHint), findsNothing);
      expect(
        tester.getSemantics(tab),
        isSemantics(label: 'Wardrobe', value: ''),
      );
    });

    testWidgets('Add a Piece has its own row, then a line above each group', (
      tester,
    ) async {
      await pumpWardrobe(tester);
      expect(find.byType(SliverGrid), findsNWidgets(4));
      final dividers = find.byType(WardrobeGroupDivider);
      expect(dividers, findsNWidgets(3));

      final add = tester.getRect(find.byType(AddPieceTile));
      final coat = tileRect(tester, 'coat');
      final topNew = tileRect(tester, 'top-new');
      final shoes = tileRect(tester, 'shoes-1');
      expect(coat.left, add.left, reason: 'Outerwear starts its own row');
      expect(coat.size, add.size, reason: 'Add a Piece keeps the tile size');
      expect(topNew.left, add.left, reason: 'Tops start a new row');
      expect(tileRect(tester, 'top-old').top, topNew.top);
      expect(shoes.left, add.left);

      Rect line(int i) => tester.getRect(
        find.descendant(of: dividers.at(i), matching: find.byType(Container)),
      );
      expect(line(0).top, greaterThan(add.bottom));
      expect(line(0).bottom, lessThan(coat.top));
      expect(line(1).top, greaterThan(coat.bottom));
      expect(line(1).bottom, lessThan(topNew.top));
      expect(
        line(2).bottom,
        lessThan(shoes.top),
        reason: 'no line after the last group',
      );
    });

    testWidgets(
      'an empty wardrobe shows the empty state, with no tile or line',
      (tester) async {
        await pumpWardrobe(tester, items: []);
        expect(find.text('Your Wardrobe Is Empty'), findsOneWidget);
        expect(find.text('Add a Piece'), findsOneWidget);
        expect(find.byType(AddPieceTile), findsNothing);
        expect(find.byType(WardrobeGroupDivider), findsNothing);
      },
    );

    testWidgets('categories with no pieces get no row and no line', (
      tester,
    ) async {
      await pumpWardrobe(
        tester,
        items: [
          testItem('coat', ClothingCategory.outerwear),
          testItem('bag', ClothingCategory.accessory),
        ],
      );
      expect(shownTiles(tester), ['add', 'coat', 'bag']);
      expect(find.byType(SliverGrid), findsNWidgets(3));
      expect(find.byType(WardrobeGroupDivider), findsNWidgets(2));
    });

    testWidgets('all six categories run head to toe, newest first', (
      tester,
    ) async {
      await pumpWardrobe(
        tester,
        // Tall enough that every row is built.
        size: const Size(393, 1600),
        items: [
          testItem('bag', ClothingCategory.accessory),
          testItem('jeans', ClothingCategory.bottom),
          testItem('boots', ClothingCategory.shoes),
          testItem('dress', ClothingCategory.dress),
          testItem('tee-old', ClothingCategory.top),
          testItem('coat', ClothingCategory.outerwear),
          testItem('tee-new', ClothingCategory.top, minute: 9),
        ],
      );
      expect(shownTiles(tester), [
        'add',
        'coat',
        'tee-new',
        'tee-old',
        'dress',
        'jeans',
        'boots',
        'bag',
      ]);
      expect(find.byType(WardrobeGroupDivider), findsNWidgets(6));
    });

    testWidgets('one category gets one line, under Add a Piece', (
      tester,
    ) async {
      await pumpWardrobe(
        tester,
        items: [
          testItem('tee', ClothingCategory.top),
          testItem('shirt', ClothingCategory.top, minute: 1),
        ],
      );
      expect(shownTiles(tester), ['add', 'shirt', 'tee']);
      expect(find.byType(WardrobeGroupDivider), findsOneWidget);
      expect(
        tileRect(tester, 'shirt').top,
        greaterThan(tester.getRect(find.byType(AddPieceTile)).bottom),
      );
    });

    test('grouping keeps the order and never makes an empty group', () {
      final items = [
        testItem('coat', ClothingCategory.outerwear),
        testItem('tee', ClothingCategory.top),
        testItem('shirt', ClothingCategory.top),
        testItem('bag', ClothingCategory.accessory),
      ];
      expect(
        [
          for (final group in groupByCategory(items))
            [for (final item in group) item.id],
        ],
        [
          ['coat'],
          ['tee', 'shirt'],
          ['bag'],
        ],
      );
      expect(groupByCategory(const []), isEmpty);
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

    testWidgets('builds in dark mode, with pieces still on off-white', (
      tester,
    ) async {
      await pumpWardrobe(tester);
      ProviderScope.containerOf(tester.element(find.byType(WardrobeScreen)))
          .read(appBrightnessProvider.notifier)
          .setDark(true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final surface = tester.widget<Container>(
        find
            .descendant(
              of: find.byWidgetPredicate(
                (w) => w is PieceTile && w.item.id == 'coat',
              ),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (surface.decoration! as BoxDecoration).color!.toARGB32(),
        AppColors.pieceSurface.darkColor.toARGB32(),
      );
      await openPiece(tester, 'coat');
      expect(tester.takeException(), isNull);
    });

    testWidgets('tap targets are at least 44 pt', (tester) async {
      await pumpWardrobe(tester);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    });
  });

  group('detail', () {
    testWidgets('the Type sheet saves only when a type is tapped', (
      tester,
    ) async {
      final app = await pumpWardrobe(tester);
      await openPiece(tester, 'coat');
      final row = find.widgetWithText(CupertinoListTile, 'Type');
      expect(
        find.descendant(of: row, matching: find.text('Not Set')),
        findsOne,
      );
      expect(_marksOn(row), findsOneWidget);

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(
        find.text('Wool Coat'),
        findsOneWidget,
        reason: 'opens on Outerwear',
      );
      await tester.tap(find.text('Dress'));
      await tester.pumpAndSettle();
      expect(find.text('Wool Coat'), findsNothing);
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();
      expect(find.byType(AppSheetFrame), findsNothing);
      expect(
        (await app.items()).firstWhere((i) => i.id == 'coat').type,
        isNull,
      );

      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dress'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work Dress'));
      await tester.pumpAndSettle();

      expect(find.byType(AppSheetFrame), findsNothing);
      final coat = (await app.items()).firstWhere((i) => i.id == 'coat');
      expect(coat.type, GarmentType.workDress);
      expect(coat.updatedAt.isAfter(coat.createdAt), isTrue);
      expect(
        find.descendant(of: row, matching: find.text('Work Dress')),
        findsOne,
      );
      expect(_marksOn(row), findsNothing);
      expect(find.text('Dress'), findsOneWidget, reason: 'the title');
    });

    testWidgets('Delete Piece says how many saved outfits go with it, if any', (
      tester,
    ) async {
      final app = await pumpWardrobe(tester);
      final repository = SavedOutfitsRepository(app.db);
      for (final outfit in [
        ['coat', 'top-old'],
        ['coat', 'top-new'],
      ]) {
        await repository.save(outfit);
      }
      for (final (id, message) in [
        ('coat', 'This will remove 2 saved outfits.'),
        ('top-new', 'This will remove 1 saved outfit.'),
        ('shoes-1', null),
      ]) {
        await openPiece(tester, id);
        await tester.tap(find.text('Delete Piece'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widgetList<Text>(
                find.descendant(
                  of: find.byType(AppSheetFrame),
                  matching: find.byType(Text),
                ),
              )
              .map((t) => t.data),
          ['Delete This Piece?', ?message, 'Delete', 'Cancel'],
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        GoRouter.of(tester.element(find.byType(PieceDetailScreen))).pop();
        await tester.pumpAndSettle();
      }
      expect(app.repository.deleted, isEmpty);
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

    testWidgets('a failed type change says so and keeps the old one', (
      tester,
    ) async {
      final app = await pumpWardrobe(tester);
      await openPiece(tester, 'top-new');
      app.repository.failWith = Exception('locked');
      await tester.tap(find.text('Type'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sweater'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text("Couldn't Change Type"), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      app.repository.failWith = null;
      final top = (await app.items()).firstWhere((i) => i.id == 'top-new');
      expect(top.type, GarmentType.polo);
      expect(find.text('Polo'), findsOneWidget);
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
