import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

/// T-shirt glyph (CupertinoIcons has none); takes size and colour from IconTheme like an Icon.
class TshirtIcon extends StatelessWidget {
  const TshirtIcon({super.key, this.filled = false});

  final bool filled;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final size = theme.size ?? AppIconSize.standard;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _TshirtPainter(
          color: theme.color ?? AppColors.primaryText.resolveFrom(context),
          filled: filled,
        ),
      ),
    );
  }
}

class _TshirtPainter extends CustomPainter {
  const _TshirtPainter({required this.color, required this.filled});

  final Color color;
  final bool filled;

  // Outline in a unit square, clockwise from the left of the collar.
  static const _points = [
    (0.385, 0.2),
    (0.615, 0.2),
    (0.83, 0.285),
    (0.94, 0.47),
    (0.8, 0.54),
    (0.75, 0.47),
    (0.75, 0.84),
    (0.25, 0.84),
    (0.25, 0.47),
    (0.2, 0.54),
    (0.06, 0.47),
    (0.17, 0.285),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final path = Path()..moveTo(_points[0].$1 * s, _points[0].$2 * s);
    path.quadraticBezierTo(
      0.5 * s,
      0.35 * s,
      _points[1].$1 * s,
      _points[1].$2 * s,
    );
    for (final (x, y) in _points.skip(2)) {
      path.lineTo(x * s, y * s);
    }
    path.close();

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.068
      ..strokeJoin = StrokeJoin.round;
    if (filled) canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(_TshirtPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.filled != filled;
}
