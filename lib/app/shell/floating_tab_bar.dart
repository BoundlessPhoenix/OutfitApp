import 'dart:math' as math;
import 'dart:ui' show ImageFilter, SemanticsRole, lerpDouble;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart'
    show
        Drag,
        DragStartBehavior,
        HorizontalDragGestureRecognizer,
        PointerDeviceKind,
        kTouchSlop;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/warning_mark.dart';

/// Blurred capsule tab bar floating above the home indicator; its highlight follows the page swipe.
class FloatingTabBar extends StatefulWidget {
  const FloatingTabBar({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.pages,
    required this.onTap,
  });

  final List<AppTab> tabs;
  final int currentIndex;

  /// The tab pages; the highlight slides with their scroll position.
  final PageController pages;
  final ValueChanged<int> onTap;

  /// Gap between the bar and the bottom of the screen.
  static double bottomGap(EdgeInsets padding) => math.max(
    padding.bottom - AppTabBar.homeIndicatorOverlap,
    AppTabBar.minBottomGap,
  );

  /// Bottom inset that keeps content clear of the bar.
  static double contentInset(EdgeInsets padding) =>
      bottomGap(padding) + AppTabBar.height + AppTabBar.contentGap;

  @override
  State<FloatingTabBar> createState() => _FloatingTabBarState();
}

class _FloatingTabBarState extends State<FloatingTabBar>
    with SingleTickerProviderStateMixin {
  // Hops the highlight across when a tap jumps the page; idle at 1.
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: AppMotion.tabHighlightHop,
    value: 1,
  );
  double _hopFrom = 0;

  // Where the highlight was last drawn, in pages.
  late double _shown = widget.currentIndex.toDouble();
  bool _reduced = false;
  Drag? _drag;

  List<AppTab> get tabs => widget.tabs;
  PageController get pages => widget.pages;

  @override
  void didUpdateWidget(FloatingTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_reduced || _drag != null) return;
    if (oldWidget.currentIndex == widget.currentIndex) return;
    // A tap jumps the pages: idle at the new tab, far from where the highlight was drawn.
    final jumped =
        pages.hasClients &&
        !pages.position.isScrollingNotifier.value &&
        (_pagePosition() - _shown).abs() > 0.5;
    // A new target mid-hop restarts from where the highlight is drawn, never backwards.
    if (jumped || _hop.isAnimating) {
      _hopFrom = _shown;
      _hop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _hop.dispose();
    super.dispose();
  }

  // Page pixels per pixel of pill travel: one tab slot moves one page.
  double _dragScale(double itemWidth) =>
      pages.position.viewportDimension / itemWidth;

  void _onDragStart(DragStartDetails details) {
    if (!pages.hasClients) return;
    _hop.value = 1;
    _drag = pages.position.drag(details, () => _drag = null);
  }

  void _onDragUpdate(DragUpdateDetails details, double itemWidth) {
    // Pill right means next page, which is a leftward drag on the pages.
    final delta = -details.delta.dx * _dragScale(itemWidth);
    _drag?.update(
      DragUpdateDetails(
        sourceTimeStamp: details.sourceTimeStamp,
        delta: Offset(delta, 0),
        primaryDelta: delta,
        globalPosition: details.globalPosition,
        localPosition: details.localPosition,
      ),
    );
  }

  void _onDragEnd(DragEndDetails details) {
    final drag = _drag;
    if (drag == null) return;
    // Unscaled: the page physics only needs the direction; scaling overshot a tab.
    var velocity = -(details.primaryVelocity ?? 0);
    if (_reduced) {
      // Land exactly on the target tab so the release snaps without a settle animation.
      final position = pages.position;
      final page = pages.page!;
      final nudge = velocity == 0 ? 0.0 : (velocity < 0 ? 0.5 : -0.5);
      final target = (page + nudge).round().clamp(0, tabs.length - 1);
      final remaining = position.pixels - target * position.viewportDimension;
      drag.update(
        DragUpdateDetails(
          delta: Offset(remaining, 0),
          primaryDelta: remaining,
          globalPosition: details.globalPosition,
        ),
      );
      velocity = 0;
    }
    drag.end(
      DragEndDetails(
        velocity: Velocity(pixelsPerSecond: Offset(velocity, 0)),
        primaryVelocity: velocity,
        globalPosition: details.globalPosition,
      ),
    );
  }

  void _onDragCancel() => _drag?.cancel();

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final reduced = _reduced = AppMotion.reduced(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTabBar.sideInset + padding.left,
        0,
        AppTabBar.sideInset + padding.right,
        FloatingTabBar.bottomGap(padding),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadow.resolveFrom(context),
              blurRadius: AppTabBar.shadowBlur,
              offset: const Offset(0, AppTabBar.shadowOffset),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: AppTabBar.blur,
              sigmaY: AppTabBar.blur,
            ),
            child: Container(
              height: AppTabBar.height,
              padding: const EdgeInsets.all(AppTabBar.highlightInset),
              decoration: BoxDecoration(
                color: AppColors.tabBarFill.resolveFrom(context),
                borderRadius: BorderRadius.circular(AppRadius.chip),
                border: Border.all(
                  color: AppColors.tabBarBorder.resolveFrom(context),
                  width: 0.5,
                ),
              ),
              child: AnimatedBuilder(
                animation: Listenable.merge([pages, _hop]),
                builder: (context, _) =>
                    _buildItems(context, _shown = _highlightPosition(reduced)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  double _pagePosition() {
    final page = pages.hasClients ? pages.page : null;
    return (page ?? widget.currentIndex.toDouble()).clamp(0, tabs.length - 1);
  }

  double _highlightPosition(bool reduced) {
    // Under Reduce Motion the highlight jumps between tabs.
    if (reduced) return widget.currentIndex.toDouble();
    final page = _pagePosition();
    if (_hop.value == 1) return page;
    return lerpDouble(
      _hopFrom,
      page,
      Curves.easeOutCubic.transform(_hop.value),
    )!;
  }

  Widget _buildItems(BuildContext context, double page) {
    final localizations = CupertinoLocalizations.of(context);
    final accent = AppColors.accent.resolveFrom(context);
    final inactive = AppColors.secondaryText.resolveFrom(context);
    final nearest = page.round();
    final currentIndex = widget.currentIndex;
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth / tabs.length;
        return Semantics(
          role: SemanticsRole.tabBar,
          explicitChildNodes: true,
          child: Stack(
            children: [
              Positioned(
                left: page * itemWidth,
                width: itemWidth,
                top: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.accentTint.resolveFrom(context),
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: _TabItem(
                        tab: tabs[i],
                        active: i == nearest,
                        selected: i == currentIndex,
                        color: Color.lerp(
                          inactive,
                          accent,
                          (1 - (page - i).abs()).clamp(0.0, 1.0),
                        )!,
                        hint: localizations.tabSemanticsLabel(
                          tabIndex: i + 1,
                          tabCount: tabs.length,
                        ),
                        onTap: () => widget.onTap(i),
                      ),
                    ),
                ],
              ),
              // Dragging the highlight swipes the pages; clicks elsewhere stay taps.
              Positioned(
                left: page * itemWidth,
                width: itemWidth,
                top: 0,
                bottom: 0,
                child: RawGestureDetector(
                  behavior: HitTestBehavior.translucent,
                  excludeFromSemantics: true,
                  gestures: {
                    _SloppyHorizontalDrag:
                        GestureRecognizerFactoryWithHandlers<
                          _SloppyHorizontalDrag
                        >(_SloppyHorizontalDrag.new, (drag) {
                          drag
                            ..dragStartBehavior = DragStartBehavior.down
                            ..maxFlingVelocity = AppTabBar.maxFlingVelocity
                            ..onStart = _onDragStart
                            ..onUpdate = ((d) => _onDragUpdate(d, itemWidth))
                            ..onEnd = _onDragEnd
                            ..onCancel = _onDragCancel;
                        }),
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Needs touch slop for every pointer, so a wobbly mouse click stays a tap.
class _SloppyHorizontalDrag extends HorizontalDragGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) => globalDistanceMoved.abs() > (deviceTouchSlop ?? kTouchSlop);
}

class _TabItem extends ConsumerWidget {
  const _TabItem({
    required this.tab,
    required this.active,
    required this.selected,
    required this.color,
    required this.hint,
    required this.onTap,
  });

  final AppTab tab;

  /// Nearest to the current page: shows the filled icon.
  final bool active;

  /// The router's tab, for VoiceOver.
  final bool selected;
  final Color color;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warning = tab.warning;
    final warned = warning != null && ref.watch(warning);
    return Semantics(
      role: SemanticsRole.tab,
      selected: selected,
      button: true,
      label: tab.label,
      value: warned ? tab.warningLabel : null,
      hint: hint,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: IconTheme.merge(
          data: IconThemeData(color: color, size: AppIconSize.standard),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  active ? tab.activeIcon : tab.icon,
                  if (warned)
                    Positioned(
                      top: AppTabBar.warningMarkShift.dy,
                      right: -AppTabBar.warningMarkShift.dx,
                      child: WarningMark(
                        size: AppTabBar.warningMark,
                        ring: AppColors.raisedBackground.resolveFrom(context),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppTabBar.labelGap),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.tabLabel(context).copyWith(
                  color: color,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
