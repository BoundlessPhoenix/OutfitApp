import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/features/outfits/outfit_preview_models.dart';
import 'package:outfit_app/features/outfits/outfits_screen.dart';
import 'package:outfit_app/features/outfits/sample_outfits.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';

Future<void> pumpOutfits(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const CupertinoApp(home: OutfitsScreen()));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('pieces stack head to toe: outerwear, top, bottom, shoes', (
    tester,
  ) async {
    await pumpOutfits(tester);

    final rows = tester.widgetList<PieceRow>(find.byType(PieceRow)).toList();
    final slots = [for (final r in rows) r.piece.slot];
    expect(slots, [
      PieceSlot.outerwear,
      PieceSlot.top,
      PieceSlot.bottom,
      PieceSlot.shoes,
    ]);

    double topOf(PieceSlot slot) => tester
        .getTopLeft(
          find.byWidgetPredicate((w) => w is PieceRow && w.piece.slot == slot),
        )
        .dy;
    expect(topOf(PieceSlot.outerwear), lessThan(topOf(PieceSlot.top)));
    expect(topOf(PieceSlot.top), lessThan(topOf(PieceSlot.bottom)));
    expect(topOf(PieceSlot.bottom), lessThan(topOf(PieceSlot.shoes)));
  });

  test('body order holds even when sample data is out of order', () {
    const shoes = SamplePiece(
      name: 'Shoes',
      slot: PieceSlot.shoes,
      shape: PieceShape.sneakers,
      color: SampleColors.white,
    );
    const top = SamplePiece(
      name: 'Top',
      slot: PieceSlot.top,
      shape: PieceShape.tee,
      color: SampleColors.white,
    );
    const outfit = SampleOutfit(pieces: [shoes, top], reasons: []);
    expect(outfit.piecesInBodyOrder, [top, shoes]);
  });

  testWidgets('"Another idea" shows the next sample outfit', (tester) async {
    await pumpOutfits(tester);
    final first = sampleOccasions.first.outfits[0].pieces.first.name;
    final second = sampleOccasions.first.outfits[1].pieces.first.name;
    expect(find.text(first), findsOneWidget);

    await tester.tap(find.text('Another idea'));
    await tester.pumpAndSettle();

    expect(find.text(first), findsNothing);
    expect(find.text(second), findsOneWidget);
  });

  testWidgets('choosing an occasion shows its outfit', (tester) async {
    await pumpOutfits(tester);
    final occasion = sampleOccasions[1];

    await tester.tap(find.text(occasion.label));
    await tester.pumpAndSettle();

    expect(find.text(occasion.outfits.first.pieces.first.name), findsOneWidget);
  });

  testWidgets('Save toggles to Saved', (tester) async {
    await pumpOutfits(tester);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsOneWidget);

    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsOneWidget);
  });

  test('every sample occasion has at least one outfit', () {
    for (final occasion in sampleOccasions) {
      expect(occasion.outfits, isNotEmpty, reason: occasion.label);
    }
  });

  testWidgets('action buttons stack at large text sizes', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpOutfits(tester);

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('Another idea')).dy,
      lessThan(tester.getTopLeft(find.text('Save')).dy),
    );
  });
}
