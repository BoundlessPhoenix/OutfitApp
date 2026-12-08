import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/widgets/piece_art.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/features/outfits/widgets/piece_image.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';
import 'package:outfit_engine/outfit_engine.dart';

import '../../../helpers/test_app.dart';

void main() {
  setUp(() {
    imageCache
      ..clear()
      ..clearLiveImages();
  });

  testWidgets('a picture that fails to decode shows the category silhouette', (
    tester,
  ) async {
    final item = testItem('scarf', ClothingCategory.accessory);
    FakePieceImage.brokenPaths.add(item.imagePath);
    addTearDown(FakePieceImage.brokenPaths.clear);
    const size = Size(120, 80);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [pieceImageProvider.overrideWithValue(FakePieceImage.new)],
        child: CupertinoApp(
          home: Center(
            child: PieceImage(item: item, size: size),
          ),
        ),
      ),
    );
    expect(find.byType(PieceArt), findsNothing);

    Object? decodeError;
    await tester.runAsync(
      () => precacheImage(
        PieceImage.providerFor(
          FakePieceImage.new,
          item,
          size,
          tester.view.devicePixelRatio,
        ),
        tester.element(find.byType(PieceImage)),
        onError: (error, _) => decodeError = error,
      ),
    );
    await tester.pump();

    expect(decodeError, isNotNull);
    expect(tester.takeException(), isNull);
    final art = tester.widget<PieceArt>(find.byType(PieceArt));
    expect(art.shape, ClothingCategory.accessory.shape);
    expect(Size(art.width, art.height), size);
    expect(findPieceImage(item.imagePath), findsOneWidget);
  });
}
