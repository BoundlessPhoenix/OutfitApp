import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/app.dart';
import 'package:outfit_app/app/app_brightness.dart';
import 'package:outfit_app/app/shell/floating_tab_bar.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/add_piece_button.dart';
import 'package:outfit_app/app/widgets/piece_surface.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_screen.dart';
import 'package:outfit_app/features/wardrobe/piece_detail_screen.dart';
import 'package:outfit_app/features/wardrobe/widgets/piece_tile.dart';
import 'package:outfit_app/platform/photo_source.dart';

import '../helpers/fixture_wardrobe.dart';
import '../helpers/test_app.dart';

const _phone = Size(393, 852);
const _pureWhite = 0xFFFFFFFF;

Future<void> goDark(WidgetTester tester) async {
  ProviderScope.containerOf(tester.element(find.byType(OutfitApp)))
      .read(appBrightnessProvider.notifier)
      .setDark(true);
  await tester.pumpAndSettle();
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(FloatingTabBar),
      matching: find.text(label),
    ),
  );
  await tester.pumpAndSettle();
}

/// The fill of the first decorated Container under [of].
int fillUnder(WidgetTester tester, Finder of) {
  final box = tester
      .widgetList<Container>(
        find.descendant(of: of, matching: find.byType(Container)),
      )
      .firstWhere((c) => c.decoration is BoxDecoration);
  return (box.decoration! as BoxDecoration).color!.toARGB32();
}

int textColor(WidgetTester tester, Finder of) => tester
    .widget<Text>(find.descendant(of: of, matching: find.text('Add a Piece')))
    .style!
    .color!
    .toARGB32();

void expectOffWhiteSurface(WidgetTester tester, Finder within, String where) {
  final surface = find.descendant(
    of: within,
    matching: find.byType(PieceSurface),
  );
  expect(surface, findsWidgets, reason: where);
  final fill = fillUnder(tester, surface.first);
  expect(fill, AppColors.pieceSurface.darkColor.toARGB32(), reason: where);
  expect(fill, isNot(_pureWhite), reason: where);
}

void main() {
  setUp(() => OutfitDeck.nudged = true);

  testWidgets('every Add a Piece control shares the muted teal in dark mode', (
    tester,
  ) async {
    final tint = AppColors.accentTint.darkColor.toARGB32();
    final ink = AppColors.accent.darkColor.toARGB32();
    final app = await pumpTestApp(tester, size: _phone);
    await goDark(tester);

    final onOutfits = find.byType(AddPieceButton).hitTestable();
    expect(fillUnder(tester, onOutfits), tint, reason: 'Outfits empty state');
    expect(textColor(tester, onOutfits), ink);
    expect(
      fillUnder(tester, onOutfits),
      isNot(AppColors.accentFill.darkColor.toARGB32()),
    );

    await openTab(tester, 'Wardrobe');
    final onWardrobe = find.byType(AddPieceButton).hitTestable();
    expect(fillUnder(tester, onWardrobe), tint, reason: 'Wardrobe empty state');
    expect(textColor(tester, onWardrobe), ink);

    await app.repository.seed(fixtureWardrobe);
    await tester.pumpAndSettle();
    final tile = find.byType(AddPieceTile);
    expect(fillUnder(tester, tile), tint, reason: 'grid tile');
    expect(textColor(tester, tile), ink);
  });

  testWidgets('dark mode keeps every cutout on the off-white surface', (
    tester,
  ) async {
    final photos = FakePhotoSource()
      ..chosen.add(const PickedPhoto('photos/shirt.jpg'));
    await pumpTestApp(
      tester,
      size: _phone,
      items: fixtureWardrobe,
      outfitSeed: fixtureSeed,
      photos: photos,
    );
    await goDark(tester);
    expectOffWhiteSurface(tester, find.byType(OutfitCard).first, 'outfit card');

    await openTab(tester, 'Wardrobe');
    expectOffWhiteSurface(tester, find.byType(PieceTile).first, 'grid tile');

    await tester.tap(find.byType(PieceTile).first);
    await tester.pumpAndSettle();
    expectOffWhiteSurface(
      tester,
      find.byType(PieceDetailScreen),
      'piece screen',
    );
    GoRouter.of(tester.element(find.byType(PieceDetailScreen))).pop();
    await tester.pumpAndSettle();

    final add = find.byType(AddPieceTile);
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose Photo'));
    await tester.pumpAndSettle();
    expectOffWhiteSurface(
      tester,
      find.byType(AddPieceScreen),
      'New Piece preview',
    );
  });
}
