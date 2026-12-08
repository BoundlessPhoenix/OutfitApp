import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:outfit_app/app/theme.dart';

/// Switches light/dark under a fading snapshot of the old look, so the whole UI crossfades.
class ThemeCrossfade extends StatefulWidget {
  const ThemeCrossfade({
    super.key,
    required this.brightness,
    required this.builder,
  });

  final Brightness brightness;
  final Widget Function(BuildContext context, Brightness shown) builder;

  @override
  State<ThemeCrossfade> createState() => _ThemeCrossfadeState();
}

class _ThemeCrossfadeState extends State<ThemeCrossfade>
    with SingleTickerProviderStateMixin {
  final _boundary = GlobalKey();
  final _holes = <_ThemeCrossfadeHoleState>{};
  late Brightness _shown = widget.brightness;
  late final AnimationController _fade = AnimationController(vsync: this)
    ..addStatusListener(_onFadeStatus);
  late final Animation<double> _opacity = ReverseAnimation(
    CurvedAnimation(parent: _fade, curve: Curves.easeInOutCubic),
  )..addListener(_onFadeTick);
  ui.Image? _snapshot;
  // The old look's status bar, kept while the old snapshot still dominates.
  SystemUiOverlayStyle? _oldStatusBar;
  List<RRect> _holeShapes = const [];
  bool _swapScheduled = false;

  // Caps snapshot memory on 3x screens; it's only on screen briefly, fading.
  static const double _maxSnapshotRatio = 2;

  @override
  void didUpdateWidget(ThemeCrossfade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.brightness != _shown) _scheduleSwap();
  }

  @override
  void dispose() {
    _fade.dispose();
    _snapshot?.dispose();
    super.dispose();
  }

  void _scheduleSwap() {
    if (_swapScheduled) return;
    _swapScheduled = true;
    WidgetsBinding.instance
      ..addPostFrameCallback(_swap)
      ..scheduleFrame();
  }

  // Runs right after a frame is painted, so the snapshot is exactly what's on screen.
  void _swap(Duration _) {
    _swapScheduled = false;
    if (!mounted || widget.brightness == _shown) return;
    final boundary = _boundary.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary ||
        !boundary.hasSize ||
        boundary.size.isEmpty) {
      setState(() => _shown = widget.brightness);
      return;
    }
    var stale = false;
    assert(() {
      stale = boundary.debugNeedsPaint;
      return true;
    }());
    if (stale) {
      _scheduleSwap();
      return;
    }

    final media = MediaQueryData.fromView(View.of(context));
    final image = boundary.toImageSync(
      pixelRatio: math.min(media.devicePixelRatio, _maxSnapshotRatio),
    );
    final previous = _snapshot;
    setState(() {
      // Mid-fade, keep whichever status bar is on screen now.
      _oldStatusBar ??= _statusBarFor(_shown);
      _shown = widget.brightness;
      _snapshot = image;
      _holeShapes = [for (final hole in _holes) ?hole.shapeIn(boundary)];
    });
    previous?.dispose();
    _fade
      ..duration = media.reduceMotion || media.disableAnimations
          ? AppMotion.themeFadeReduced
          : AppMotion.themeToggle
      ..forward(from: 0);
  }

  // Same status bar fields cupertino_ui's nav bars set.
  static SystemUiOverlayStyle _statusBarFor(Brightness brightness) {
    final style = brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;
    return SystemUiOverlayStyle(
      statusBarColor: style.statusBarColor,
      statusBarBrightness: style.statusBarBrightness,
      statusBarIconBrightness: style.statusBarIconBrightness,
      systemStatusBarContrastEnforced: style.systemStatusBarContrastEnforced,
    );
  }

  void _onFadeTick() {
    if (_oldStatusBar != null && _opacity.value < 0.5) {
      setState(() => _oldStatusBar = null);
    }
  }

  void _onFadeStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    final done = _snapshot;
    setState(() => _snapshot = null);
    done?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final oldStatusBar = _oldStatusBar;
    return RepaintBoundary(
      key: _boundary,
      child: Stack(
        fit: StackFit.expand,
        // Sits above the app, so there's no Directionality yet.
        alignment: Alignment.topLeft,
        children: [
          widget.builder(context, _shown),
          if (snapshot != null)
            // Input waits for the fade, so nothing moves under the frozen snapshot.
            AbsorbPointer(
              child: ExcludeSemantics(
                child: FadeTransition(
                  opacity: _opacity,
                  child: ClipPath(
                    clipper: _Holes(_holeShapes),
                    child: RawImage(image: snapshot, fit: BoxFit.fill),
                  ),
                ),
              ),
            ),
          if (oldStatusBar != null)
            AnnotatedRegion<SystemUiOverlayStyle>(
              value: oldStatusBar,
              child: const SizedBox.expand(),
            ),
        ],
      ),
    );
  }
}

class _Holes extends CustomClipper<Path> {
  const _Holes(this.holes);

  final List<RRect> holes;

  @override
  Path getClip(Size size) {
    final cut = Path();
    for (final hole in holes) {
      cut.addRRect(hole);
    }
    return Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      cut,
    );
  }

  @override
  bool shouldReclip(_Holes oldClipper) => oldClipper.holes != holes;
}

/// Stays live through a theme crossfade, for a widget that animates the change itself.
class ThemeCrossfadeHole extends StatefulWidget {
  const ThemeCrossfadeHole({
    super.key,
    required this.radius,
    required this.child,
  });

  final Radius radius;
  final Widget child;

  @override
  State<ThemeCrossfadeHole> createState() => _ThemeCrossfadeHoleState();
}

class _ThemeCrossfadeHoleState extends State<ThemeCrossfadeHole> {
  _ThemeCrossfadeState? _host;

  @override
  void initState() {
    super.initState();
    _host = context.findAncestorStateOfType<_ThemeCrossfadeState>()
      ?.._holes.add(this);
  }

  @override
  void dispose() {
    _host?._holes.remove(this);
    super.dispose();
  }

  RRect? shapeIn(RenderBox ancestor) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(ancestor),
      Offset.zero & box.size,
    );
    return RRect.fromRectAndRadius(rect, widget.radius);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
