import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

/// Clothing silhouette drawn for a piece that has no photo.
enum PieceShape {
  jacket,
  tee,
  shirt,
  sweater,
  dress,
  trousers,
  skirt,
  sneakers,
  boots,
  dressShoes,
  bag,
}

/// Placeholder clothing silhouette on a soft tile; stands in for a photo.
class PieceArt extends StatelessWidget {
  const PieceArt({
    super.key,
    required this.shape,
    required this.color,
    required this.width,
    required this.height,
    this.tile = true,
  });

  final PieceShape shape;
  final Color color;
  final double width;
  final double height;

  /// False draws the bare silhouette, for use as an icon.
  final bool tile;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: tile
          ? BoxDecoration(
              color: AppColors.artTile.resolveFrom(context),
              borderRadius: BorderRadius.circular(AppRadius.tile),
            )
          : null,
      padding: tile ? const EdgeInsets.all(AppSpacing.sm) : null,
      child: CustomPaint(
        painter: _SilhouettePainter(
          shape: shape,
          fill: color,
          outline: AppColors.artOutline.resolveFrom(context),
        ),
      ),
    );
  }
}

class _SilhouettePainter extends CustomPainter {
  _SilhouettePainter({
    required this.shape,
    required this.fill,
    required this.outline,
  });

  final PieceShape shape;
  final Color fill;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final design = _designSize(shape);
    final scale = math.min(
      size.width / design.width,
      size.height / design.height,
    );
    canvas
      ..save()
      ..translate(
        (size.width - design.width * scale) / 2,
        (size.height - design.height * scale) / 2,
      )
      ..scale(scale);

    final fillPaint = Paint()..color = fill;
    final linePaint = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 / scale
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    // Seams and buttons contrast with the fabric itself, light on dark and dark on light.
    final detailPaint = Paint()
      ..color = fill.computeLuminance() < 0.2
          ? AppColors.artDetailOnDark
          : AppColors.artDetailOnLight
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 / scale
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    void draw(Path body, [Path? details]) {
      canvas
        ..drawPath(body, fillPaint)
        ..drawPath(body, linePaint);
      if (details != null) canvas.drawPath(details, detailPaint);
    }

    switch (shape) {
      case PieceShape.tee:
        draw(_tee());
      case PieceShape.shirt:
        draw(_longSleeveTop(neckDepth: 22), _shirtDetails());
      case PieceShape.sweater:
        draw(_sweater(), _sweaterDetails());
      case PieceShape.jacket:
        draw(_jacket(), _jacketDetails());
      case PieceShape.dress:
        draw(_dress(), _dressDetails());
      case PieceShape.trousers:
        draw(_trousers(), _trouserDetails());
      case PieceShape.skirt:
        draw(_skirt(), _skirtDetails());
      case PieceShape.sneakers:
      case PieceShape.boots:
      case PieceShape.dressShoes:
        final shoe = _shoe(shape);
        // Back shoe first, nudged up-right, then the front shoe.
        draw(
          shoe.body.shift(const Offset(18, 0)),
          shoe.details.shift(const Offset(18, 0)),
        );
        draw(
          shoe.body.shift(const Offset(0, 10)),
          shoe.details.shift(const Offset(0, 10)),
        );
      case PieceShape.bag:
        _drawBag(canvas, fillPaint, linePaint);
    }
    canvas.restore();
  }

  static Size _designSize(PieceShape shape) => switch (shape) {
    PieceShape.sneakers ||
    PieceShape.boots ||
    PieceShape.dressShoes => const Size(120, 56),
    _ => const Size(100, 100),
  };

  // Shapes are drawn in a 100x100 box (shoes: 100x46 each).

  static Path _tee() => Path()
    ..moveTo(35, 12)
    ..quadraticBezierTo(50, 24, 65, 12)
    ..lineTo(86, 20)
    ..lineTo(98, 42)
    ..lineTo(82, 49)
    ..lineTo(77, 40)
    ..lineTo(77, 92)
    ..lineTo(23, 92)
    ..lineTo(23, 40)
    ..lineTo(18, 49)
    ..lineTo(2, 42)
    ..lineTo(14, 20)
    ..close();

  static Path _longSleeveTop({required double neckDepth}) => Path()
    ..moveTo(36, 10)
    ..lineTo(50, neckDepth)
    ..lineTo(64, 10)
    ..lineTo(85, 18)
    ..lineTo(96, 84)
    ..lineTo(85, 86)
    ..lineTo(76, 40)
    ..lineTo(76, 94)
    ..lineTo(24, 94)
    ..lineTo(24, 40)
    ..lineTo(15, 86)
    ..lineTo(4, 84)
    ..lineTo(15, 18)
    ..close();

  static Path _shirtDetails() {
    final p = Path()
      ..moveTo(36, 10)
      ..lineTo(42, 27)
      ..lineTo(50, 22)
      ..lineTo(58, 27)
      ..lineTo(64, 10)
      ..moveTo(50, 22)
      ..lineTo(50, 94);
    for (final y in [36.0, 52.0, 68.0, 84.0]) {
      p.addOval(Rect.fromCircle(center: Offset(54, y), radius: 1.2));
    }
    return p;
  }

  static Path _sweater() => Path()
    ..moveTo(36, 10)
    ..quadraticBezierTo(50, 22, 64, 10)
    ..lineTo(85, 18)
    ..lineTo(96, 84)
    ..lineTo(85, 86)
    ..lineTo(76, 40)
    ..lineTo(77, 94)
    ..lineTo(23, 94)
    ..lineTo(24, 40)
    ..lineTo(15, 86)
    ..lineTo(4, 84)
    ..lineTo(15, 18)
    ..close();

  static Path _sweaterDetails() => Path()
    ..moveTo(23.5, 86)
    ..lineTo(76.5, 86)
    ..moveTo(5.5, 76)
    ..lineTo(16.5, 78)
    ..moveTo(94.5, 76)
    ..lineTo(83.5, 78);

  static Path _jacket() => Path()
    ..moveTo(34, 10)
    ..lineTo(50, 42)
    ..lineTo(66, 10)
    ..lineTo(87, 18)
    ..lineTo(97, 86)
    ..lineTo(85, 88)
    ..lineTo(77, 40)
    ..lineTo(78, 95)
    ..lineTo(22, 95)
    ..lineTo(23, 40)
    ..lineTo(15, 88)
    ..lineTo(3, 86)
    ..lineTo(13, 18)
    ..close();

  static Path _jacketDetails() => Path()
    ..moveTo(50, 42)
    ..lineTo(50, 95)
    ..moveTo(34, 10)
    ..lineTo(40, 32)
    ..lineTo(46, 34)
    ..moveTo(66, 10)
    ..lineTo(60, 32)
    ..lineTo(54, 34)
    ..moveTo(29, 72)
    ..lineTo(41, 72)
    ..moveTo(59, 72)
    ..lineTo(71, 72);

  // Cap sleeves, fitted bodice, waist seam and a flared skirt.
  static Path _dress() => Path()
    ..moveTo(37, 6)
    ..quadraticBezierTo(50, 18, 63, 6)
    ..lineTo(74, 9)
    ..lineTo(81, 22)
    ..lineTo(71, 26)
    ..lineTo(67, 44)
    ..lineTo(90, 92)
    ..quadraticBezierTo(50, 100, 10, 92)
    ..lineTo(33, 44)
    ..lineTo(29, 26)
    ..lineTo(19, 22)
    ..lineTo(26, 9)
    ..close();

  static Path _dressDetails() => Path()
    ..moveTo(33.5, 44)
    ..lineTo(66.5, 44)
    ..moveTo(43, 44)
    ..lineTo(36, 93)
    ..moveTo(57, 44)
    ..lineTo(64, 93);

  static Path _trousers() => Path()
    ..moveTo(24, 4)
    ..lineTo(76, 4)
    ..lineTo(83, 96)
    ..lineTo(59, 96)
    ..lineTo(50, 32)
    ..lineTo(41, 96)
    ..lineTo(17, 96)
    ..close();

  static Path _trouserDetails() => Path()
    ..moveTo(24.6, 12)
    ..lineTo(75.4, 12)
    ..moveTo(50, 12)
    ..lineTo(50, 32);

  static Path _skirt() => Path()
    ..moveTo(31, 12)
    ..lineTo(69, 12)
    ..lineTo(86, 86)
    ..quadraticBezierTo(50, 94, 14, 86)
    ..close();

  static Path _skirtDetails() => Path()
    ..moveTo(29.2, 20)
    ..lineTo(70.8, 20)
    ..moveTo(40, 20)
    ..lineTo(34, 89)
    ..moveTo(60, 20)
    ..lineTo(66, 89);

  static ({Path body, Path details}) _shoe(PieceShape shape) => switch (shape) {
    PieceShape.boots => (
      body: Path()
        ..moveTo(10, 0)
        ..lineTo(42, 0)
        ..lineTo(44, 20)
        ..quadraticBezierTo(86, 22, 98, 34)
        ..lineTo(98, 46)
        ..lineTo(8, 46)
        ..close(),
      details: Path()
        ..moveTo(8.3, 40)
        ..lineTo(98, 40),
    ),
    PieceShape.dressShoes => (
      body: Path()
        ..moveTo(4, 30)
        ..quadraticBezierTo(6, 18, 22, 18)
        ..lineTo(46, 20)
        ..quadraticBezierTo(76, 22, 98, 36)
        ..lineTo(98, 44)
        ..lineTo(4, 44)
        ..close(),
      details: Path()
        ..moveTo(4, 40)
        ..lineTo(98, 40),
    ),
    _ => (
      body: Path()
        ..moveTo(4, 26)
        ..quadraticBezierTo(4, 12, 16, 12)
        ..lineTo(34, 12)
        ..quadraticBezierTo(42, 4, 52, 9)
        ..lineTo(72, 20)
        ..quadraticBezierTo(94, 24, 98, 34)
        ..lineTo(98, 46)
        ..lineTo(4, 46)
        ..close(),
      details: Path()
        ..moveTo(4, 38)
        ..lineTo(98, 38)
        ..moveTo(46, 14)
        ..lineTo(52, 22)
        ..moveTo(54, 16)
        ..lineTo(60, 25),
    ),
  };

  void _drawBag(Canvas canvas, Paint fillPaint, Paint linePaint) {
    final handle = Path()
      ..moveTo(33, 36)
      ..quadraticBezierTo(33, 8, 50, 8)
      ..quadraticBezierTo(67, 8, 67, 36);
    final strap = Paint()
      ..color = fill
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final strapOutline = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = strap.strokeWidth + linePaint.strokeWidth * 2
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawPath(handle, strapOutline)
      ..drawPath(handle, strap);
    final body = Path()
      ..moveTo(14, 34)
      ..lineTo(86, 34)
      ..lineTo(80, 94)
      ..lineTo(20, 94)
      ..close();
    canvas
      ..drawPath(body, fillPaint)
      ..drawPath(body, linePaint);
  }

  @override
  bool shouldRepaint(_SilhouettePainter old) =>
      old.shape != shape || old.fill != fill || old.outline != outline;
}
