import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_list_section.dart';
import 'package:outfit_app/app/widgets/piece_surface.dart';
import 'package:outfit_app/data/saved_outfits_repository.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/outfits/widgets/piece_image.dart';
import 'package:outfit_app/features/saved/saved_outfit_screen.dart';
import 'package:outfit_app/features/saved/saved_screen.dart';
import 'package:outfit_engine/outfit_engine.dart';

import '../../helpers/fixture_wardrobe.dart';
import '../../helpers/test_app.dart';

const _phone = Size(393, 852);

const _everything = [
  'bag-tan',
  'jeans-dark',
  'sneakers-white',
  'coat-camel',
  'tee-white',
];
const _dress = ['boots-brown', 'dress-black'];

/// The fixture app, on the Saved tab once [outfits] are saved oldest first.
Future<TestApp> pumpSaved(
  WidgetTester tester,
  List<List<String>> outfits, {
  Size size = _phone,
}) async {
  final app = await pumpTestApp(
    tester,
    size: size,
    items: fixtureWardrobe,
    outfitSeed: fixtureSeed,
  );
  var minute = 0;
  final repository = SavedOutfitsRepository(
    app.db,
    clock: () => DateTime.utc(2026, 12, 3, 9, minute++),
  );
  for (final ids in outfits) {
    await repository.save(ids);
  }
  await openTab(tester, 'Saved');
  return app;
}

/// Each card's piece ids, top to bottom.
List<List<String>> savedRows(WidgetTester tester) => [
  for (final row in tester.widgetList<Row>(
    find.descendant(of: find.byType(SavedScreen), matching: find.byType(Row)),
  ))
    if (row.children case [PieceImage(), ...])
      [for (final piece in row.children.cast<PieceImage>()) piece.item.id],
];

Future<void> openRow(WidgetTester tester, int index) async {
  final rows = find.descendant(
    of: find.byType(SavedScreen),
    matching: find.byType(PieceSurface),
  );
  await tester.tap(rows.at(index));
  await tester.pumpAndSettle();
}

Future<void> confirmUnsave(WidgetTester tester) async {
  await tester.tap(find.text('Unsave Outfit'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Unsave'));
}

final page = find.byType(SavedOutfitScreen);
final pageCard = find.descendant(of: page, matching: find.byType(OutfitCard));

void main() {
  setUp(() => OutfitDeck.nudged = true);

  testWidgets('a right swipe shows on Saved; open it, unsave it, and Saved '
      'is empty', (tester) async {
    await pumpTestApp(
      tester,
      size: _phone,
      items: fixtureWardrobe,
      outfitSeed: fixtureSeed,
    );
    await tester.fling(find.byType(OutfitCard), const Offset(200, 0), 1500);
    await tester.pumpAndSettle();
    await openTab(tester, 'Saved');
    expect(savedRows(tester), [fixtureIdea(0)]);

    await openRow(tester, 0);
    expect(tester.widget<OutfitCard>(pageCard).outfit.ids, fixtureIdea(0));

    await confirmUnsave(tester);
    await tester.pumpAndSettle();
    expect(page, findsNothing);
    expect(savedRows(tester), isEmpty);
    expect(find.text('No Saved Outfits Yet'), findsOneWidget);
  });

  testWidgets("a list that can't be read says so", (tester) async {
    final app = await pumpTestApp(tester, size: _phone);
    await app.db.customStatement('DROP TABLE saved_outfits');
    await openTab(tester, 'Saved');
    expect(find.text("Your Saved Outfits Didn't Open"), findsOneWidget);
  });

  testWidgets('cards are newest first, thumbnails head to toe in equal slots, '
      'each one button', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpSaved(tester, [_everything, _dress]);

    expect(savedRows(tester), [
      ['dress-black', 'boots-brown'],
      ['coat-camel', 'tee-white', 'jeans-dark', 'sneakers-white', 'bag-tan'],
    ]);
    for (final id in [..._everything, ..._dress]) {
      expect(findPieceImage('wardrobe/$id/thumb.png'), findsOneWidget);
    }
    final slots = tester
        .widgetList<PieceImage>(
          find.descendant(
            of: find.byType(SavedScreen),
            matching: find.byType(PieceImage),
          ),
        )
        .map((p) => p.size)
        .toSet();
    // (393 - 2 x 16 list - 2 x 12 card - 4 x 8 gaps) / 5.
    expect(slots, {const Size(61, AppSaved.rowArtHeight)});
    expect(
      tester.getSemantics(find.bySemanticsLabel('Outfit: Dress, Shoes')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  for (final reduceMotion in [false, true]) {
    testWidgets('Cancel keeps it; Unsave waits for the page to leave, then '
        'the card ${reduceMotion ? 'goes at once' : 'folds away'}', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(reduceMotion: reduceMotion);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpSaved(tester, [_everything, _dress]);
      await openRow(tester, 0);

      await tester.tap(find.text('Unsave Outfit'));
      await tester.pumpAndSettle();
      expect(find.text('Unsave This Outfit?'), findsOneWidget);
      expect(find.text('Your clothes stay in your wardrobe.'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);

      await confirmUnsave(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(page, findsOneWidget, reason: 'still drawn while sliding away');
      expect(tester.widget<OutfitCard>(pageCard).outfit.ids, [
        'dress-black',
        'boots-brown',
      ]);
      expect(savedRows(tester), hasLength(2), reason: 'unsaved once it leaves');

      // Card plus the gap below it.
      const full = AppSaved.rowArtHeight + AppSpacing.md * 3;
      final folding = find.descendant(
        of: find.byType(SavedScreen),
        matching: find.byType(SizeTransition),
      );
      var folded = false;
      for (var i = 0; i < 100 && savedRows(tester).length == 2; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        if (folding.evaluate().isNotEmpty) {
          final height = tester.getSize(folding).height;
          folded |= height > 0 && height < full;
        }
      }
      expect(page, findsNothing);
      expect(folded, !reduceMotion);
      expect(savedRows(tester), [
        ['coat-camel', 'tee-white', 'jeans-dark', 'sneakers-white', 'bag-tan'],
      ]);
    });
  }

  testWidgets('the empty state shows at once on opening, and fades in only '
      'once the last card has folded away', (tester) async {
    final app = await pumpTestApp(
      tester,
      size: _phone,
      items: fixtureWardrobe,
      outfitSeed: fixtureSeed,
    );
    final empty = find.text('No Saved Outfits Yet');
    double opacity() => tester
        .widget<SliverFadeTransition>(
          find.ancestor(of: empty, matching: find.byType(SliverFadeTransition)),
        )
        .opacity
        .value;
    await tester.tap(tabBarItem('Saved'));
    for (var i = 0; i < 10 && empty.evaluate().isEmpty; i++) {
      await tester.pump();
    }
    expect(opacity(), 1);

    await SavedOutfitsRepository(app.db).save(_dress);
    await tester.pumpAndSettle();
    await openRow(tester, 0);
    await confirmUnsave(tester);
    final folding = find.descendant(
      of: find.byType(SavedScreen),
      matching: find.byType(SizeTransition),
    );
    for (var i = 0; i < 100 && folding.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    // An unrelated change re-emits the list mid-fold.
    await app.repository.updateItem(
      'tee-white',
      category: ClothingCategory.dress,
    );
    final seen = <double>[];
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (empty.evaluate().isNotEmpty) seen.add(opacity());
    }
    expect(seen.first, 0);
    expect(seen, [...seen]..sort());
    expect(seen.last, 1);
  });

  for (final (size, scale) in [(_phone, 1.0), (const Size(393, 460), 3.0)]) {
    testWidgets('${size.height} pt tall at ${scale}x text, the outfit fills '
        'the space above Unsave Outfit, never below the art floor', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpSaved(tester, [_everything], size: size);
      await openRow(tester, 0);
      expect(tester.takeException(), isNull);

      final card = tester.getRect(pageCard);
      final unsave = tester.getRect(find.byType(AppListSection));
      expect(card.width, size.width - AppSpacing.lg * 2);
      expect(unsave.bottom, lessThanOrEqualTo(size.height));
      if (scale == 1) {
        expect(unsave.top - card.bottom, closeTo(0, 1));
      } else {
        expect(card.height, closeTo(OutfitCard.minHeight, 0.01));
      }
    });
  }

  testWidgets('tapping the outfit shows and hides piece labels', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpSaved(tester, [_dress]);
    await openRow(tester, 0);
    final label = find.descendant(of: page, matching: find.text('Dress'));
    expect(label, findsNothing);
    expect(
      tester.getSemantics(pageCard),
      isSemantics(label: 'Outfit', onTapHint: 'Show labels'),
    );
    expect(
      tester.getSemantics(find.text('Unsave Outfit')),
      isSemantics(label: 'Unsave Outfit', isButton: true, hasTapAction: true),
    );

    await tester.tap(pageCard);
    await tester.pumpAndSettle();
    expect(label, findsOneWidget);
    expect(
      tester.getSemantics(pageCard),
      isSemantics(label: 'Outfit', onTapHint: 'Hide labels'),
    );

    await tester.tap(pageCard);
    await tester.pumpAndSettle();
    expect(label, findsNothing);
    semantics.dispose();
  });

  testWidgets('an open outfit follows a category change that keeps its order', (
    tester,
  ) async {
    final app = await pumpSaved(tester, [
      ['tee-white', 'sneakers-white'],
    ]);
    await openRow(tester, 0);

    await app.repository.updateItem(
      'tee-white',
      category: ClothingCategory.dress,
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<OutfitCard>(pageCard).outfit.pieces.map((p) => p.category),
      [ClothingCategory.dress, ClothingCategory.shoes],
    );
  });
}
