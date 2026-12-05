import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/theme_crossfade.dart';

/// Light/dark pill: knob left with a sun for light, right with a moon and stars for dark.
class ThemeToggle extends StatefulWidget {
  const ThemeToggle({
    super.key,
    required this.dark,
    required this.onChanged,
    this.semanticLabel,
  });

  final bool dark;
  final ValueChanged<bool> onChanged;
  final String? semanticLabel;

  @override
  State<ThemeToggle> createState() => _ThemeToggleState();
}

class _ThemeToggleState extends State<ThemeToggle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: AppMotion.themeToggle,
    value: widget.dark ? 1 : 0,
  );
  bool _dragging = false;

  static const double _travel = AppThemeToggle.width - AppThemeToggle.height;

  @override
  void didUpdateWidget(ThemeToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dark != widget.dark && !_dragging) _settle(widget.dark);
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _settle(bool dark) =>
      _t.animateTo(dark ? 1 : 0, curve: Curves.easeInOutCubic);

  void _commit(bool dark) {
    _settle(dark);
    if (dark == widget.dark) return;
    HapticFeedback.lightImpact();
    widget.onChanged(dark);
  }

  void _onDragEnd(DragEndDetails details) {
    _dragging = false;
    final v = details.primaryVelocity ?? 0;
    _commit(v.abs() > AppThemeToggle.flingVelocity ? v > 0 : _t.value >= 0.5);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      toggled: widget.dark,
      label: widget.semanticLabel,
      onTap: () => _commit(!widget.dark),
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTap: () => _commit(!widget.dark),
        onHorizontalDragStart: (_) {
          _dragging = true;
          _t.stop();
        },
        onHorizontalDragUpdate: (d) => _t.value += d.delta.dx / _travel,
        onHorizontalDragEnd: _onDragEnd,
        onHorizontalDragCancel: () {
          _dragging = false;
          _settle(widget.dark);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: (AppSizes.minTapTarget - AppThemeToggle.height) / 2,
          ),
          // The pill animates itself, so the app's theme crossfade leaves it live.
          child: ThemeCrossfadeHole(
            radius: const Radius.circular(AppThemeToggle.height / 2),
            child: CustomPaint(
              size: const Size(AppThemeToggle.width, AppThemeToggle.height),
              painter: _ToggleScene(_t),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the whole pill for progress t: 0 = day, 1 = night.
class _ToggleScene extends CustomPainter {
  _ToggleScene(this.t) : super(repaint: t);

  final Animation<double> t;

  static double _phase(double t, double start, double end) =>
      ((t - start) / (end - start)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final t = this.t.value;
    final h = size.height;
    final w = size.width;
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(h / 2),
    );

    canvas.drawRRect(
      track,
      Paint()..color = Color.lerp(AppThemeToggle.sky, AppThemeToggle.night, t)!,
    );
    canvas.drawRRect(
      track.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = AppThemeToggle.nightBorder.withValues(
          alpha: AppThemeToggle.nightBorder.a * t,
        ),
    );

    canvas.save();
    canvas.clipRRect(track);
    _paintClouds(canvas, w, h, 1 - _phase(t, 0, 0.5), t);
    _paintStars(canvas, h, t);

    final r = h / 2 - AppThemeToggle.knobInset;
    final c = Offset(AppThemeToggle.knobInset + r + (w - h) * t, h / 2);
    final glow = 1 - _phase(t, 0, 0.6);
    if (glow > 0) {
      canvas.drawCircle(
        c,
        h / 2,
        Paint()
          ..color = AppThemeToggle.sunGlow.withValues(
            alpha: AppThemeToggle.sunGlow.a * glow,
          ),
      );
    }

    // The moon is the knob minus a sliding "shadow" disc.
    final knob = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final bite = Path()
      ..addOval(
        Rect.fromCircle(
          center: c + Offset(r * (2.2 - 1.65 * t), -r * 0.35 * t),
          radius: r * 0.85,
        ),
      );
    final body = Path.combine(PathOperation.difference, knob, bite);
    canvas.drawShadow(body, AppThemeToggle.knobShadow, 1.5, false);
    canvas.drawPath(
      body,
      Paint()..color = Color.lerp(AppThemeToggle.sun, AppThemeToggle.moon, t)!,
    );

    final craters = _phase(t, 0.5, 1);
    if (craters > 0) {
      final paint = Paint()
        ..color = AppThemeToggle.crater.withValues(
          alpha: AppThemeToggle.crater.a * craters,
        );
      canvas.save();
      canvas.clipPath(body);
      canvas.drawCircle(c + Offset(-r * 0.5, -r * 0.1), r * 0.17, paint);
      canvas.drawCircle(c + Offset(-r * 0.25, r * 0.5), r * 0.12, paint);
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintClouds(
    Canvas canvas,
    double w,
    double h,
    double opacity,
    double t,
  ) {
    if (opacity <= 0) return;
    final paint = Paint()
      ..color = AppThemeToggle.cloud.withValues(
        alpha: AppThemeToggle.cloud.a * opacity,
      );
    void cloud(Offset at, double s) {
      canvas.drawCircle(at + Offset(-5 * s, 1 * s), 3.6 * s, paint);
      canvas.drawCircle(at + Offset(0, -1.5 * s), 5 * s, paint);
      canvas.drawCircle(at + Offset(5 * s, 1 * s), 3.6 * s, paint);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            at.dx - 8.6 * s,
            at.dy,
            at.dx + 8.6 * s,
            at.dy + 4.6 * s,
          ),
          Radius.circular(2.3 * s),
        ),
        paint,
      );
    }

    final drift = 12 * t;
    cloud(Offset(w - 22 + drift, h * 0.6), 1);
    cloud(Offset(w - 12 + drift, h * 0.3), 0.55);
  }

  void _paintStars(Canvas canvas, double h, double t) {
    const stars = [
      (13.0, 0.33, 3.4),
      (25.0, 0.62, 2.4),
      (9.0, 0.7, 1.4),
      (29.0, 0.26, 1.2),
    ];
    for (final (i, (x, y, r)) in stars.indexed) {
      final o = _phase(t, 0.35 + i * 0.12, 0.65 + i * 0.12);
      if (o <= 0) continue;
      final paint = Paint()..color = AppThemeToggle.star.withValues(alpha: o);
      final at = Offset(x - 6 * (1 - o), h * y);
      if (r > 2) {
        canvas.drawPath(_sparkle(at, r * (0.6 + 0.4 * o)), paint);
      } else {
        canvas.drawCircle(at, r * 0.7, paint);
      }
    }
  }

  // Four-point star with pinched sides.
  static Path _sparkle(Offset c, double r) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 - math.pi / 2;
      final len = i.isEven ? r : r * 0.32;
      final p = c + Offset(math.cos(a) * len, math.sin(a) * len);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(_ToggleScene oldDelegate) => oldDelegate.t != t;
}
