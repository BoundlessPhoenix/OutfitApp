import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/piece_art.dart';

void main() {
  const fill = Color(0xFF7A3B52);

  testWidgets('the dress paints a filled, outlined body with seams', (
    tester,
  ) async {
    await tester.pumpWidget(
      CupertinoTheme(
        data: AppTheme.of(Brightness.light),
        child: const Center(
          child: PieceArt(
            shape: PieceShape.dress,
            color: fill,
            width: 120,
            height: 120,
          ),
        ),
      ),
    );

    final paint = find.descendant(
      of: find.byType(PieceArt),
      matching: find.byType(CustomPaint),
    );
    expect(
      tester.renderObject(paint),
      paints
        ..path(color: fill, style: PaintingStyle.fill)
        ..path(style: PaintingStyle.stroke)
        ..path(color: AppColors.artDetailOnDark, style: PaintingStyle.stroke),
    );
    expect(tester.takeException(), isNull);
  });
}
