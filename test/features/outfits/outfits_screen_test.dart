import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/shell/floating_tab_bar.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/add_piece_button.dart';
import 'package:outfit_app/app/widgets/empty_state.dart';
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/data/saved_outfits_repository.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/outfits/occasions.dart';
import 'package:outfit_app/features/outfits/outfit_deck_controller.dart';
import 'package:outfit_app/features/outfits/outfit_view.dart';
import 'package:outfit_app/features/outfits/outfits_screen.dart';
import 'package:outfit_app/features/outfits/widgets/occasion_selector.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_needs.dart';
import 'package:outfit_app/features/outfits/widgets/piece_image.dart';
import 'package:outfit_app/features/outfits/widgets/swipe_wash.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_screen.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';
import 'package:outfit_app/features/wardrobe/wardrobe_screen.dart';
import 'package:outfit_app/platform/photo_source.dart';
import 'package:outfit_engine/outfit_engine.dart';

import '../../helpers/fixture_wardrobe.dart';
import '../../helpers/test_app.dart';

const _phone = Size(393, 852);

/// An in-memory database holding [items] (the fixture wardrobe by default), closed after the test.
Future<AppDatabase> fixtureDatabase(
  WidgetTester tester, {
  List<ClothingItem>? items,
}) async {
  final db = openTestDatabase();
  await FakeWardrobeRepository(db).seed(items ?? fixtureWardrobe);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
  return db;
}

/// The Outfits screen alone on [db] (the fixture wardrobe by default).
Future<AppDatabase> pumpOutfitsNoSettle(
  WidgetTester tester, {
  AppDatabase? db,
  bool reduceMotion = false,
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final database = db ?? await fixtureDatabase(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...testOverrides(database), ...overrides],
      child: CupertinoApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(reduceMotion: reduceMotion),
          child: child!,
        ),
        home: const OutfitsScreen(),
      ),
    ),
  );
  // The wardrobe loads over a few frames.
  for (var i = 0; i < 20 && card.evaluate().isEmpty; i++) {
    await tester.pump();
  }
  // The nudge's ticker starts on the frame after the deck's first.
  await tester.pump();
  return database;
}

Future<AppDatabase> pumpOutfits(
  WidgetTester tester, {
  AppDatabase? db,
  bool reduceMotion = false,
  List<Override> overrides = const [],
}) async {
  final database = await pumpOutfitsNoSettle(
    tester,
    db: db,
    reduceMotion: reduceMotion,
    overrides: overrides,
  );
  await tester.pumpAndSettle();
  return database;
}

final card = find.byType(OutfitCard);

/// Real saved outfits whose read (for the deck) or save a test can hold.
class HeldSaves extends SavedOutfitsRepository {
  HeldSaves(super.db);

  Completer<void>? holdIds;

  /// When set, saves wait for it and store nothing.
  Completer<void>? holdSave;

  @override
  Future<Set<String>> ids() async {
    await holdIds?.future;
    return super.ids();
  }

  @override
  Future<void> save(Iterable<String> pieceIds) =>
      holdSave?.future ?? super.save(pieceIds);

  Override get asOverride =>
      savedOutfitsRepositoryProvider.overrideWithValue(this);
}

Future<void> skip(WidgetTester tester) async {
  await tester.fling(card, const Offset(-200, 0), 1500);
  await tester.pumpAndSettle();
}

Future<void> saveShown(WidgetTester tester) async {
  await tester.fling(card, const Offset(200, 0), 1500);
  await tester.pumpAndSettle();
}

final skirt = testItem(
  'skirt-plaid',
  ClothingCategory.bottom,
  minute: 12,
  type: GarmentType.kneeLengthSkirt,
);

/// The fixture wardrobe's ranking once [skirt] is added.
final grown = fixtureRanking(wardrobe: [...fixtureWardrobe, skirt]);

OutfitView shownOutfit(WidgetTester tester) =>
    tester.widget<OutfitCard>(card).outfit;

List<String> shownIds(WidgetTester tester) => shownOutfit(tester).ids;

/// The saved outfit id of fixture idea [index].
String savedId(int index) => savedOutfitId(fixtureIdea(index));

Future<List<String>> savedIds(AppDatabase db) async => [
  for (final row in await db.select(db.savedOutfits).get()) row.pieceIds,
];

String firstLabel(OutfitView outfit) => outfit.pieces.first.displayLabel;

final sheetTitle = find.text('Occasion');

Finder get sheet => find.ancestor(
  of: sheetTitle,
  matching: find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.scopesRoute == true,
  ),
);

Finder tile(String label) => find.ancestor(
  of: find.descendant(of: sheet, matching: find.text(label)),
  matching: find.byType(CupertinoButton),
);

Future<void> chooseOccasion(WidgetTester tester, Occasion occasion) async {
  await tester.tap(find.byType(OccasionSelector).hitTestable());
  await tester.pumpAndSettle();
  await tester.ensureVisible(tile(occasion.label));
  await tester.pumpAndSettle();
  await tester.tap(tile(occasion.label));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    OutfitDeck.nudged = true;
    imageCache
      ..clear()
      ..clearLiveImages();
  });

  testWidgets('shows the engine\'s ideas as real pictures, head to toe', (
    tester,
  ) async {
    await pumpOutfits(tester);
    expect(shownIds(tester), fixtureIdea(0));

    final rows = tester.widgetList<PieceRow>(find.byType(PieceRow)).toList();
    expect([for (final r in rows) r.piece.id], fixtureIdea(0));
    for (final row in rows) {
      expect(findPieceImage(row.piece.imagePath), findsOneWidget);
    }
    double topOf(PieceRow row) => tester
        .getTopLeft(find.byWidgetPredicate((w) => w is PieceRow && w == row))
        .dy;
    for (var i = 1; i < rows.length; i++) {
      expect(
        rows[i].piece.category.index,
        greaterThan(rows[i - 1].piece.category.index),
      );
      expect(topOf(rows[i]), greaterThan(topOf(rows[i - 1])));
    }
  });

  test('a dress takes the room of a top and bottoms', () {
    expect(
      PieceRow.weightFor(ClothingCategory.dress),
      PieceRow.weightFor(ClothingCategory.top) +
          PieceRow.weightFor(ClothingCategory.bottom),
    );
    // Five pieces with top and bottoms is the tallest shape; the dress never raises the floor.
    const pieces = 5;
    const weight = 100 + 100 + 116 + 64 + 64;
    expect(
      OutfitCard.minHeight,
      OutfitCard.padding * 2 +
          OutfitCard.gap * (pieces - 1) +
          weight * AppOutfitCard.minArtUnit,
    );
  });

  for (final scale in [1.0, 3.0]) {
    testWidgets('each occasion starts at its best idea, on a card of one '
        'size (${scale}x text)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpOutfits(tester);
      final rect = tester.getRect(card);
      final screen = tester.view.physicalSize.width;

      expect(rect.left, AppOutfitCard.sideMargin);
      expect(screen - rect.right, AppOutfitCard.sideMargin);
      expect(AppOutfitCard.sideMargin, greaterThanOrEqualTo(32));
      if (scale == 1) expect(rect.height, greaterThan(500));

      for (final occasion in Occasion.values) {
        if (occasion != Occasion.everyday) {
          await chooseOccasion(tester, occasion);
        }
        for (var i = 0; i < 2; i++) {
          final reason = '${occasion.label} idea $i';
          expect(
            shownIds(tester),
            fixtureIdea(i, occasion: occasion),
            reason: reason,
          );
          expect(tester.getRect(card), rect, reason: reason);
          // Pictures fit without scrolling inside the card.
          final inner = tester.state<ScrollableState>(
            find.descendant(of: card, matching: find.byType(Scrollable)),
          );
          expect(
            inner.position.maxScrollExtent,
            closeTo(0, 0.01),
            reason: reason,
          );
          await skip(tester);
        }
      }
    });
  }

  testWidgets('a dress outfit gives the dress a top and bottoms\' height', (
    tester,
  ) async {
    final db = await fixtureDatabase(
      tester,
      items: [
        testItem('dress', ClothingCategory.dress, type: GarmentType.workDress),
      ],
    );
    await pumpOutfits(tester, db: db);
    expect(shownIds(tester), ['dress']);

    final outfit = shownOutfit(tester);
    final unit = OutfitCard.artUnitFor(outfit, tester.getSize(card).height);
    final dress = tester.widget<PieceRow>(find.byType(PieceRow));
    expect(dress.picture.height, (216 * unit).floorToDouble());
  });

  testWidgets('pictures alone never make the card scroll inside', (
    tester,
  ) async {
    await pumpOutfits(tester);
    final inner = find.descendant(of: card, matching: find.byType(Scrollable));
    for (var i = 0; i < 5; i++) {
      final position = tester.state<ScrollableState>(inner).position;
      expect(position.maxScrollExtent, 0, reason: 'outfit $i');
      await tester.drag(card, const Offset(0, -200));
      await tester.pump();
      expect(position.pixels, 0, reason: 'outfit $i');
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(card));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(const Offset(-200, 0));
      await gesture.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('labels are hidden until the outfit is tapped', (tester) async {
    await pumpOutfits(tester);
    final outfit = shownOutfit(tester);
    final name = firstLabel(outfit);
    expect(find.text(name), findsNothing);

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(name)).dx,
      greaterThan(tester.getCenter(card).dx),
    );
    for (final piece in outfit.pieces) {
      expect(find.text(piece.displayLabel), findsOneWidget);
    }

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text(name), findsNothing);
  });

  testWidgets('with Reduce Motion, labels and swipes snap without animating', (
    tester,
  ) async {
    await pumpOutfits(tester, reduceMotion: true);
    final name = firstLabel(shownOutfit(tester));
    final before = tester.getTopLeft(card);

    await tester.tap(card);
    await tester.pump();
    final shownAt = tester.getTopLeft(find.text(name));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text(name)), shownAt);

    await tester.timedDrag(
      card,
      const Offset(60, 0),
      const Duration(milliseconds: 600),
    );
    await tester.pump();
    expect(tester.getTopLeft(card), before);

    await tester.fling(card, const Offset(-200, 0), 1500);
    await tester.pump();
    await tester.pump();
    expect(shownIds(tester), fixtureIdea(1));
    final landedAt = tester.getTopLeft(card);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(card), landedAt);
  });

  testWidgets('swiping right past the threshold saves and shows the next', (
    tester,
  ) async {
    final db = await pumpOutfits(tester);
    expect(shownIds(tester), fixtureIdea(0));

    final gesture = await tester.startGesture(tester.getCenter(card));
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveBy(const Offset(170, 0));
    await tester.pump();
    expect(find.text('Save'), findsOneWidget);

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Saved'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsNothing);
    expect(card, findsOneWidget);
    expect(shownIds(tester), fixtureIdea(1));
    expect(await savedIds(db), [savedId(0)]);
  });

  testWidgets('swiping left shows the next idea without saving', (
    tester,
  ) async {
    final db = await pumpOutfits(tester);

    final gesture = await tester.startGesture(tester.getCenter(card));
    await gesture.moveBy(const Offset(-30, 0));
    await gesture.moveBy(const Offset(-170, 0));
    await tester.pump();
    expect(find.text('Skip'), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsNothing);
    expect(shownIds(tester), fixtureIdea(1));
    expect(await savedIds(db), isEmpty);
  });

  testWidgets('a quick short fling also counts as a swipe', (tester) async {
    await pumpOutfits(tester);

    await tester.fling(card, const Offset(-80, 0), 1500);
    await tester.pumpAndSettle();
    expect(shownIds(tester), fixtureIdea(1));
  });

  testWidgets('a short slow drag springs back to the same outfit', (
    tester,
  ) async {
    await pumpOutfits(tester);
    final before = tester.getTopLeft(card);

    await tester.timedDrag(
      card,
      const Offset(60, 0),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();

    expect(card, findsOneWidget);
    expect(shownIds(tester), fixtureIdea(0));
    expect(tester.getTopLeft(card), before);
  });

  testWidgets('a swipe goes back to pictures only', (tester) async {
    await pumpOutfits(tester);

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text(firstLabel(shownOutfit(tester))), findsOneWidget);

    await saveShown(tester);
    expect(shownIds(tester), fixtureIdea(1));
    expect(find.text(firstLabel(shownOutfit(tester))), findsNothing);
  });

  testWidgets('after the last idea the deck starts over, skipping saved ones '
      'until every idea is saved', (tester) async {
    final small = [
      for (final item in fixtureWardrobe)
        if (const {
          'tee-white',
          'jeans-dark',
          'sneakers-white',
          'boots-brown',
        }.contains(item.id))
          item,
    ];
    final db = await fixtureDatabase(tester, items: small);
    final ranking = fixtureRanking(wardrobe: small);
    expect(ranking.ideas, hasLength(2));
    final [first, second] = [for (final idea in ranking.ideas) idea.ids];
    await pumpOutfits(tester, db: db);

    for (final expected in [first, second, first]) {
      expect(shownIds(tester), expected);
      await skip(tester);
    }
    await saveShown(tester);
    expect(shownIds(tester), first, reason: 'saving leaves the deck in place');
    expect(await savedIds(db), [savedOutfitId(second)]);

    await skip(tester);
    expect(shownIds(tester), first, reason: 'the saved idea is skipped');
    await saveShown(tester);
    for (final expected in [second, first, second]) {
      expect(shownIds(tester), expected, reason: 'all saved: in order');
      await skip(tester);
    }
  });

  test('the next idea is never the shown one, even the last unsaved', () {
    final ideas = [for (final idea in fixtureRanking().ideas) idea.ids];
    final state = OutfitDeckState(
      items: fixtureWardrobe,
      occasion: Occasion.everyday,
      saved: {for (final ids in ideas.skip(1)) savedOutfitId(ids)},
    );
    expect(state.current?.ids, ideas[0]);
    expect(state.next?.ids, ideas[1]);
  });

  testWidgets('a relaunch starts at Everyday\'s best unsaved idea', (
    tester,
  ) async {
    final db = await fixtureDatabase(tester);
    await pumpOutfits(tester, db: db);
    await skip(tester);
    await saveShown(tester);
    expect(shownIds(tester), fixtureIdea(2));
    await chooseOccasion(tester, Occasion.jobInterview);

    // A fresh provider scope on the same database is a relaunch.
    await tester.pumpWidget(const SizedBox());
    await pumpOutfits(tester, db: db);
    expect(find.text(Occasion.everyday.label), findsOneWidget);
    expect(shownIds(tester), fixtureIdea(0));

    await skip(tester);
    expect(shownIds(tester), fixtureIdea(2), reason: 'idea 1 is saved');
  });

  testWidgets('the next idea\'s pictures are decoded before the swipe', (
    tester,
  ) async {
    await pumpOutfits(tester);
    final size = tester.getSize(card);
    final view = OutfitView([
      for (final id in fixtureIdea(1))
        fixtureWardrobe.firstWhere((item) => item.id == id),
    ]);
    final boxes = OutfitCard.pictureSizes(view, size);

    for (final (i, item) in view.pieces.indexed) {
      final provider = PieceImage.providerFor(
        FakePieceImage.new,
        item,
        boxes[i],
        1,
      );
      final key = await provider.obtainKey(ImageConfiguration.empty);
      expect(imageCache.statusForKey(key).tracked, isTrue, reason: item.id);
    }
  });

  testWidgets('a new piece restarts the deck at the best unsaved idea', (
    tester,
  ) async {
    final db = await pumpOutfits(tester);
    await saveShown(tester);
    await skip(tester);
    expect(shownIds(tester), fixtureIdea(2));

    await FakeWardrobeRepository(db).seed([skirt]);
    await tester.pumpAndSettle();
    final unsaved = [
      for (final idea in grown.ideas)
        if (savedOutfitId(idea.ids) != savedId(0)) idea.ids,
    ];
    expect(shownIds(tester), unsaved[0]);

    await skip(tester);
    expect(shownIds(tester), unsaved[1]);
  });

  testWidgets('deleting a piece on the card restarts at a valid idea', (
    tester,
  ) async {
    final db = await pumpOutfits(tester);
    await skip(tester);
    final gone = shownIds(tester).first;
    final left = fixtureRanking(
      wardrobe: [
        for (final item in fixtureWardrobe)
          if (item.id != gone) item,
      ],
    );

    await FakeWardrobeRepository(db).deleteItem(gone);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(shownIds(tester), left.ideaAt(0)!.ids);
    expect(shownIds(tester), isNot(contains(gone)));

    await skip(tester);
    expect(shownIds(tester), left.ideaAt(1)!.ids);
  });

  testWidgets('a wardrobe change during the first load shows the newer one', (
    tester,
  ) async {
    final db = await fixtureDatabase(tester);
    final saves = HeldSaves(db)..holdIds = Completer();
    await pumpOutfitsNoSettle(tester, db: db, overrides: [saves.asOverride]);
    expect(card, findsNothing);

    await FakeWardrobeRepository(db).seed([skirt]);
    await tester.pump();
    saves.holdIds!.complete();
    await tester.pumpAndSettle();
    expect(shownIds(tester), grown.ideaAt(0)!.ids);

    await skip(tester);
    expect(shownIds(tester), grown.ideaAt(1)!.ids);
  });

  testWidgets('a slow or failed outfit save never holds up the deck', (
    tester,
  ) async {
    final db = await fixtureDatabase(tester);
    final saves = HeldSaves(db)..holdSave = Completer();
    await pumpOutfits(tester, db: db, overrides: [saves.asOverride]);

    await saveShown(tester);
    expect(shownIds(tester), fixtureIdea(1));

    saves.holdSave!.completeError(Exception('disk full'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(await savedIds(db), isEmpty);
    await skip(tester);
    expect(shownIds(tester), fixtureIdea(2));
  });

  testWidgets('VoiceOver actions save or skip without swiping', (tester) async {
    final handle = tester.ensureSemantics();
    final db = await pumpOutfits(tester);

    tester.semantics.customAction(
      find.semantics.byLabel('Outfit idea'),
      OutfitDeck.saveAction,
    );
    await tester.pumpAndSettle();
    expect(shownIds(tester), fixtureIdea(1));

    tester.semantics.customAction(
      find.semantics.byLabel('Outfit idea'),
      OutfitDeck.skipAction,
    );
    await tester.pumpAndSettle();
    expect(shownIds(tester), fixtureIdea(2));
    expect(await savedIds(db), [savedId(0)]);
    handle.dispose();
  });

  testWidgets('the occasion sheet shows a tile per occasion and switches', (
    tester,
  ) async {
    await pumpOutfits(tester);
    const interview = Occasion.jobInterview;
    expect(fixtureIdea(0, occasion: interview), isNot(fixtureIdea(0)));
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Scrollable &&
            axisDirectionToAxis(w.axisDirection) == Axis.horizontal,
      ),
      findsNothing,
    );
    final handle = tester.ensureSemantics();

    await tester.tap(find.text(Occasion.everyday.label));
    await tester.pumpAndSettle();
    expect(sheetTitle, findsOneWidget);
    for (final o in Occasion.values) {
      expect(find.semantics.byLabel(o.label), findsOne, reason: o.label);
      expect(
        find.descendant(of: sheet, matching: find.byIcon(o.icon)),
        findsOneWidget,
        reason: o.label,
      );
    }
    expect(find.byIcon(CupertinoIcons.checkmark_circle_fill), findsOneWidget);
    expect(
      tester.getSemantics(tile(Occasion.everyday.label)),
      isSemantics(isButton: true, isSelected: true, hasSelectedState: true),
    );
    expect(
      tester.getSemantics(tile(interview.label)),
      isSemantics(isButton: true, isSelected: false, hasSelectedState: true),
    );
    handle.dispose();

    await tester.tap(tile(interview.label));
    await tester.pumpAndSettle();
    expect(sheetTitle, findsNothing);
    expect(find.text(interview.label), findsOneWidget);
    expect(shownIds(tester), fixtureIdea(0, occasion: interview));
  });

  testWidgets('tapping outside the occasion sheet closes it', (tester) async {
    await pumpOutfits(tester);

    await tester.tap(find.text(Occasion.everyday.label));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();

    expect(sheetTitle, findsNothing);
    expect(shownIds(tester), fixtureIdea(0));
  });

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('dragging the occasion sheet down closes it (${kind.name})', (
      tester,
    ) async {
      await pumpOutfits(tester);
      await tester.tap(find.text(Occasion.everyday.label));
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(sheetTitle);

      final nudge = await tester.startGesture(top, kind: kind);
      for (var i = 0; i < 6; i++) {
        await nudge.moveBy(const Offset(0, 5));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await nudge.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(sheetTitle), top);

      await tester.dragFrom(top, const Offset(0, 300), kind: kind);
      await tester.pumpAndSettle();
      expect(sheetTitle, findsNothing);
      expect(shownIds(tester), fixtureIdea(0));
    });
  }

  group('debug details', () {
    for (final (name, items, note) in [
      ('an idea', null, ''),
      (
        'a poor pairing',
        [
          testItem('shirt', ClothingCategory.top, type: GarmentType.dressShirt),
          testItem(
            'shorts',
            ClothingCategory.bottom,
            type: GarmentType.sportsShorts,
          ),
        ],
        ' Poor pairings come after the others.',
      ),
    ]) {
      testWidgets('the Score pill opens why $name ranks where it does', (
        tester,
      ) async {
        final idea = fixtureRanking(wardrobe: items).ideas.first;
        expect(idea.poor, note.isNotEmpty);
        await pumpOutfits(
          tester,
          db: await fixtureDatabase(tester, items: items),
        );
        final rest = tester.getRect(card);
        expect(find.byType(ScorePill), findsNothing);

        toggleDebugDetails(tester);
        await tester.pump();
        final handle = tester.ensureSemantics();
        expect(
          tester.getSemantics(find.byType(ScorePill)),
          isSemantics(
            label: 'Score ${idea.score}, why this outfit',
            isButton: true,
            hasTapAction: true,
          ),
        );
        handle.dispose();
        expect(find.text('Score ${idea.score}'), findsOneWidget);
        expect(tester.getRect(card), rest);

        await tester.tap(find.byType(ScorePill));
        await tester.pumpAndSettle();
        expect(find.text('Why This Outfit'), findsOneWidget);
        expect(find.text('Score ${idea.score}.$note'), findsOneWidget);
        for (final c in idea.contributions) {
          expect(
            find.text('${c.points > 0 ? '+' : ''}${c.points} ${c.text}'),
            findsOneWidget,
          );
        }
      });
    }

    testWidgets('the Score pill follows the shown idea and hides again', (
      tester,
    ) async {
      await pumpOutfits(tester);
      toggleDebugDetails(tester);
      await tester.pump();
      await skip(tester);
      expect(
        find.text('Score ${fixtureRanking().ideaAt(1)!.score}'),
        findsOneWidget,
      );

      toggleDebugDetails(tester);
      await tester.pump();
      expect(find.byType(ScorePill), findsNothing);
    });
  });

  group('page wash', () {
    Color? washColor(WidgetTester tester) {
      final boxes = find.descendant(
        of: find.byType(SwipeWash),
        matching: find.byType(ColoredBox),
      );
      return boxes.evaluate().isEmpty
          ? null
          : tester.widget<ColoredBox>(boxes.first).color;
    }

    testWidgets('tints toward save in step with the drag, then fades away', (
      tester,
    ) async {
      await pumpOutfits(tester);
      expect(washColor(tester), isNull);
      final full = AppColors.saveWash.color;

      final gesture = await tester.startGesture(tester.getCenter(card));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      final part = washColor(tester)!;
      expect(tester.getRect(find.byType(SwipeWash)).top, 0);
      expect(
        tester
            .widget<CupertinoNavigationBar>(find.byType(CupertinoNavigationBar))
            .backgroundColor!
            .a,
        0,
      );
      expect(part.toARGB32() & 0xFFFFFF, full.toARGB32() & 0xFFFFFF);
      expect(part.a, greaterThan(0));
      expect(part.a, lessThan(full.a * 0.7));

      await gesture.moveBy(const Offset(200, 0));
      await tester.pump();
      expect(washColor(tester)!.a, closeTo(full.a, 0.01));
      expect(find.text('Save'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.heart_fill), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(washColor(tester), isNull);
      expect(find.text('Save'), findsNothing);
    });

    testWidgets('tints toward skip when dragged left and clears on release', (
      tester,
    ) async {
      await pumpOutfits(tester);

      final gesture = await tester.startGesture(tester.getCenter(card));
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      final color = washColor(tester)!;
      expect(
        color.toARGB32() & 0xFFFFFF,
        AppColors.skipWash.color.toARGB32() & 0xFFFFFF,
      );
      expect(find.text('Save'), findsNothing);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(washColor(tester), isNull);
      expect(shownIds(tester), fixtureIdea(0));
    });

    testWidgets('the Save and Skip labels sit clear of the dragged card', (
      tester,
    ) async {
      await pumpOutfits(tester);
      final rest = tester.getRect(card);

      for (final dx in [200.0, -200.0]) {
        final gesture = await tester.startGesture(tester.getCenter(card));
        await gesture.moveBy(Offset(dx.sign * 30, 0));
        await gesture.moveBy(Offset(dx.sign * 110, 0));
        await tester.pump();
        final label = tester.getRect(find.text(dx > 0 ? 'Save' : 'Skip'));
        // The card's edges along its centre line, ignoring the tilt.
        final shift = tester.getCenter(card).dx - rest.center.dx;
        if (dx > 0) {
          expect(label.right, lessThanOrEqualTo(rest.left + shift));
        } else {
          expect(label.left, greaterThanOrEqualTo(rest.right + shift));
        }
        await gesture.up();
        await tester.pumpAndSettle();
      }
    });
  });

  group('first-run nudge', () {
    setUp(() => OutfitDeck.nudged = false);

    testWidgets('leans right, then left, then settles, once per run', (
      tester,
    ) async {
      final db = await pumpOutfitsNoSettle(tester);
      final rest = tester.getTopLeft(card).dx;

      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getTopLeft(card).dx, greaterThan(rest + 20));
      expect(find.text('Save'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 550));
      expect(tester.getTopLeft(card).dx, lessThan(rest - 20));
      expect(find.text('Skip'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(tester.getTopLeft(card).dx, rest);
      expect(shownIds(tester), fixtureIdea(0));
      expect(OutfitDeck.nudged, isTrue);

      await tester.pumpWidget(const SizedBox());
      await pumpOutfitsNoSettle(tester, db: db);
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getTopLeft(card).dx, rest);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('is skipped under Reduce Motion', (tester) async {
      await pumpOutfitsNoSettle(tester, reduceMotion: true);
      final rest = tester.getTopLeft(card).dx;

      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getTopLeft(card).dx, rest);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('a drag during the nudge takes over', (tester) async {
      await pumpOutfitsNoSettle(tester);
      await tester.pump(const Duration(milliseconds: 400));

      await skip(tester);
      expect(shownIds(tester), fixtureIdea(1));
    });
  });

  group('empty state', () {
    final checklist = find.byType(OutfitNeeds);

    /// The instruction's three lines, top to bottom.
    List<String> lines(WidgetTester tester) => [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: checklist, matching: find.byType(Text)),
      ))
        text.data!,
    ];

    /// Nothing on the empty state reacts to a tap except Add a Piece.
    void expectOnlyAddIsTappable(WidgetTester tester) {
      final add = find.byType(AddPieceButton);
      expect(add, findsOneWidget);
      final tappable = find.descendant(
        of: find.byType(EmptyStateSliver),
        matching: find.byWidgetPredicate(
          (w) =>
              (w is GestureDetector && w.onTap != null) ||
              w is CupertinoButton ||
              (w is Semantics && w.properties.button == true),
        ),
      );
      final insideAdd = find.descendant(of: add, matching: tappable);
      expect(tappable.evaluate().length, insideAdd.evaluate().length);
      expect(insideAdd, findsWidgets);
    }

    for (final (name, items, title, first) in [
      (
        'an empty wardrobe',
        <ClothingItem>[],
        'Add Your Clothes',
        'Add a top and bottoms',
      ),
      (
        'only accessories',
        [testItem('bag', ClothingCategory.accessory)],
        'Add Your Clothes',
        'Add a top and bottoms',
      ),
      (
        'tops and shoes but no bottoms',
        [
          testItem('tee', ClothingCategory.top),
          testItem('coat', ClothingCategory.outerwear),
          testItem('sneakers', ClothingCategory.shoes),
        ],
        'Almost There',
        'Add bottoms',
      ),
      (
        'bottoms but no top',
        [testItem('jeans', ClothingCategory.bottom)],
        'Almost There',
        'Add a top',
      ),
    ]) {
      testWidgets('with $name, says in plain text what to add', (tester) async {
        final handle = tester.ensureSemantics();
        final db = await fixtureDatabase(tester, items: items);
        await pumpOutfits(tester, db: db);

        expect(find.text(title), findsOneWidget);
        expect(lines(tester), [first, 'or', 'a dress']);
        expect(
          find.descendant(of: checklist, matching: find.byType(Icon)),
          findsNothing,
          reason: 'no ticks or rings',
        );
        expectOnlyAddIsTappable(tester);
        expect(
          tester.getSemantics(checklist),
          isSemantics(label: '$first, or a dress'),
        );
        expect(find.text('Add a Piece'), findsOneWidget);
        expect(card, findsNothing);
        expect(find.byType(OccasionSelector), findsNothing);
        expect(find.text(Occasion.everyday.label), findsNothing);
        handle.dispose();
      });
    }

    test('the first line follows what is owned', () {
      expect(outfitNeedsFirstChoice({}), 'Add a top and bottoms');
      expect(outfitNeedsFirstChoice({ClothingCategory.top}), 'Add bottoms');
      expect(outfitNeedsFirstChoice({ClothingCategory.bottom}), 'Add a top');
      expect(
        outfitNeedsFirstChoice({ClothingCategory.shoes}),
        'Add a top and bottoms',
      );
    });

    testWidgets('a single dress is enough for an outfit', (tester) async {
      final db = await fixtureDatabase(
        tester,
        items: [
          testItem('dress', ClothingCategory.dress, type: GarmentType.jumpsuit),
        ],
      );
      await pumpOutfits(tester, db: db);

      expect(checklist, findsNothing);
      expect(shownIds(tester), ['dress']);
      expect(find.text(Occasion.everyday.label), findsOneWidget);
    });

    testWidgets('pieces without a type are left out, and say so when that '
        'leaves no outfit', (tester) async {
      final app = await pumpTestApp(
        tester,
        size: _phone,
        items: [
          testItem('tee', ClothingCategory.top),
          testItem('jeans', ClothingCategory.bottom, type: GarmentType.jeans),
          testItem('dress', ClothingCategory.dress),
        ],
      );
      expect(find.text('Choose a Type for Each Piece'), findsOneWidget);
      expect(
        find.text(
          'Outfits only use pieces with a type. Tap a marked piece in your '
          'wardrobe to choose one.',
        ),
        findsOneWidget,
      );
      expect(checklist, findsNothing);
      expect(find.byType(AddPieceButton), findsNothing);

      await tester.tap(find.text('Open Wardrobe'));
      await tester.pumpAndSettle();
      expect(find.byType(WardrobeScreen).hitTestable(), findsOneWidget);
      expect(
        tester.widget<FloatingTabBar>(find.byType(FloatingTabBar)).currentIndex,
        appTabs.indexWhere((t) => t.path == AppRoutes.wardrobe),
      );

      await app.repository.updateType('tee', GarmentType.tShirt);
      await openTab(tester, 'Outfits');
      expect(shownIds(tester), ['tee', 'jeans']);
      await skip(tester);
      expect(shownIds(tester), ['tee', 'jeans'], reason: 'never the dress');
    });

    testWidgets('Add a Piece jumps to Wardrobe and opens New Piece over it', (
      tester,
    ) async {
      final app = await pumpTestApp(tester, size: _phone);
      final onOutfits = find.descendant(
        of: find.byType(OutfitsScreen),
        matching: find.text('Add a Piece'),
      );
      expect(checklist, findsOneWidget);

      await tester.tap(onOutfits);
      await tester.pumpAndSettle();
      expect(find.byType(AddPieceScreen), findsOneWidget);
      expect(app.photos.takeCalls + app.photos.chooseCalls, 0);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(AddPieceScreen), findsNothing);
      expect(find.byType(WardrobeScreen).hitTestable(), findsOneWidget);
      expect(
        tester.widget<FloatingTabBar>(find.byType(FloatingTabBar)).currentIndex,
        appTabs.indexWhere((t) => t.path == AppRoutes.wardrobe),
      );

      await app.repository.seed(fixtureWardrobe);
      await openTab(tester, 'Outfits');
      expect(checklist, findsNothing);
      expect(shownIds(tester), fixtureIdea(0));
      expect(find.text(Occasion.everyday.label), findsOneWidget);
    });

    testWidgets('saving a piece added from Outfits lands on Wardrobe', (
      tester,
    ) async {
      final photos = FakePhotoSource()
        ..chosen.add(const PickedPhoto('photos/tee.jpg'));
      final app = await pumpTestApp(tester, size: _phone, photos: photos);
      await tester.tap(
        find.descendant(
          of: find.byType(OutfitsScreen),
          matching: find.text('Add a Piece'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose Photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Top'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('T-Shirt'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.byType(AddPieceScreen), findsNothing);
      expect((await app.items()).single.category, ClothingCategory.top);
      expect(find.byType(WardrobeScreen).hitTestable(), findsOneWidget);
      expect(
        tester.widget<FloatingTabBar>(find.byType(FloatingTabBar)).currentIndex,
        appTabs.indexWhere((t) => t.path == AppRoutes.wardrobe),
      );
    });

    for (final scale in [2.0, 3.0]) {
      for (final (name, item) in [
        ('what to add', testItem('tee', ClothingCategory.top)),
        ('choose a type', testItem('dress', ClothingCategory.dress)),
      ]) {
        testWidgets('$name lays out at ${scale}x text', (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await pumpOutfits(
            tester,
            db: await fixtureDatabase(tester, items: [item]),
          );
          expect(tester.takeException(), isNull);
          expect(find.byType(EmptyStateSliver), findsOneWidget);
        });
      }
    }
  });

  for (final scale in [2.0, 3.0]) {
    testWidgets('lays out at ${scale}x text, with and without labels and '
        'debug details', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpOutfits(tester);
      expect(tester.takeException(), isNull);

      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Whole words: a label too wide shrinks rather than breaking mid-word.
      for (final piece in shownOutfit(tester).pieces) {
        final label = piece.displayLabel;
        expect(
          tester
              .renderObject<RenderParagraph>(find.text(label))
              .getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: label.length),
              ),
          hasLength(1),
        );
      }

      toggleDebugDetails(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(ScorePill), findsOneWidget);

      await tester.tap(find.text(Occasion.everyday.label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('builds in ${brightness.name} mode, labels readable', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpOutfits(tester);

      expect(CupertinoTheme.brightnessOf(tester.element(card)), brightness);
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // The card is off-white in both modes, so its labels stay dark ink.
      final label = tester.renderObject<RenderParagraph>(
        find.text(firstLabel(shownOutfit(tester))),
      );
      expect(
        label.text.style!.color!.toARGB32(),
        AppColors.primaryText.color.toARGB32(),
      );
    });
  }
}
