import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/debug_details.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/wardrobe/piece_detail_screen.dart';
import 'package:outfit_app/features/wardrobe/widgets/piece_debug_section.dart';
import 'package:outfit_app/features/wardrobe/widgets/piece_tile.dart';
import 'package:outfit_engine/outfit_engine.dart';

import '../../helpers/test_app.dart';

const _navy = MeasuredColor(l: 1223, a: -4, b: -318, share: 7100);
const _white = MeasuredColor(l: 3891, a: 0, b: 0, share: 2900);

final _jeans = testItem(
  'jeans',
  ClothingCategory.bottom,
  type: GarmentType.jeans,
  analysis: PieceAnalysis(
    colors: const [_navy, _white],
    edge: 0,
    strong: 0,
    fragmentation: 100,
    aspect: 250,
    twoRun: 5000,
    legs: 5000,
    p3: true,
  ),
);

/// Each Debug Details row's title and value, top to bottom.
List<(String, String)> _rows(WidgetTester tester) => [
  for (final tile in tester.widgetList<CupertinoListTile>(
    find.descendant(
      of: find.byType(PieceDebugSection),
      matching: find.byType(CupertinoListTile),
    ),
  ))
    (
      (tile.title as Text).data!,
      tester
          .widget<Text>(
            find.descendant(
              of: find.byWidget(tile.additionalInfo!),
              matching: find.byType(Text),
            ),
          )
          .data!,
    ),
];

void main() {
  setUp(() => OutfitDeck.nudged = true);

  testWidgets('Debug Details show only while debug details are on', (
    tester,
  ) async {
    await pumpTestApp(tester, size: const Size(393, 1800), items: [_jeans]);
    await openTab(tester, 'Wardrobe');
    await tester.tap(find.byType(PieceTile));
    await tester.pumpAndSettle();
    expect(find.text('Debug Details'), findsNothing);

    ProviderScope.containerOf(tester.element(find.byType(PieceDetailScreen)))
        .read(debugDetailsProvider.notifier)
        .toggle();
    await tester.pumpAndSettle();
    expect(find.text('Debug Details'), findsOneWidget);
    expect(_rows(tester), [
      for (final (title, value, _) in pieceDebugRows(_jeans)) (title, value),
    ]);
    expect(
      tester.getTopLeft(find.text('Debug Details')).dy,
      greaterThan(tester.getTopLeft(find.text('Type').first).dy),
    );
    expect(
      tester.getTopLeft(find.text('Delete Piece')).dy,
      greaterThan(tester.getTopLeft(find.text('Debug Details')).dy),
    );
  });

  test('rows name what is stored and worked out', () {
    expect(pieceDebugRows(_jeans).map((r) => (r.$1, r.$2)), [
      ('Category', 'Bottoms'),
      ('Type', 'Jeans'),
      ('Main Color', 'Navy 71%'),
      ('Other Color', 'White 29%'),
      ('Pattern', 'Solid'),
      ('Detected Length', 'Full Length'),
      ('Formality', 'Casual to Smart Casual'),
      ('Warmth', 'Warm to Cold'),
      ('Color Profile', 'Display P3'),
      ('Analysis', 'Version ${_jeans.analysisVersion}'),
    ]);
    expect(
      pieceDebugRows(
        testItem('gown', ClothingCategory.dress, type: GarmentType.eveningGown),
      ).map((r) => (r.$1, r.$2)),
      [
        ('Category', 'Dress'),
        ('Type', 'Evening Gown'),
        ('Main Color', 'Not Analyzed Yet'),
        ('Pattern', 'Not Analyzed Yet'),
        ('Formality', 'Formal'),
        ('Warmth', 'Hot to Cool'),
        ('Color Profile', 'Not Analyzed Yet'),
        ('Analysis', 'Not Analyzed Yet'),
      ],
    );
    expect(
      pieceDebugRows(testItem('tee', ClothingCategory.top)).map((r) => r.$2),
      containsAllInOrder(['Top', 'Not Set', 'Not Set', 'Not Set']),
    );
  });

  test('swatches are the measured color, kept off pure black and white', () {
    final navy = pieceDebugRows(_jeans)[2].$3!;
    expect(navy.b, greaterThan(navy.r));
    expect(navy.b, greaterThan(navy.g));
    for (final (l, clamp) in [
      (0, AppColors.primaryText.color),
      (4096, AppColors.primaryText.darkColor),
    ]) {
      expect(
        swatchColor(MeasuredColor(l: l, a: 0, b: 0, share: 1)).toARGB32(),
        clamp.toARGB32(),
      );
    }
  });
}
