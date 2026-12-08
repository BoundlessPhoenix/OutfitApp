import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

/// Opens a bottom sheet over the whole app (tab bar included); [builder] usually returns an [AppSheetFrame].
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return Navigator.of(context, rootNavigator: true).push(
    _AppSheetRoute<T>(
      barrierColor: AppColors.scrim.resolveFrom(context),
      builder: builder,
    ),
  );
}

/// Closes the sheet [context] is in with [result]; later calls while it's closing are ignored.
void closeAppSheet<T>(BuildContext context, [T? result]) {
  final route = ModalRoute.of(context);
  if (route is _AppSheetRoute<Object?>) {
    if (route.closing) return;
    route.closing = true;
  }
  Navigator.pop(context, result);
}

/// Slides up from the bottom (fades under Reduce Motion); tap outside to close.
class _AppSheetRoute<T> extends PopupRoute<T> {
  _AppSheetRoute({required this.barrierColor, required this.builder});

  final WidgetBuilder builder;
  bool closing = false;

  @override
  final Color barrierColor;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Close';

  @override
  Duration get transitionDuration => AppSheet.open;

  @override
  Duration get reverseTransitionDuration => AppSheet.close;

  @override
  bool didPop(T? result) {
    closing = true;
    return super.didPop(result);
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (AppMotion.reduced(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    return SlideTransition(
      position: animation.drive(
        Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
      ),
      child: child,
    );
  }
}

/// The sheet card: grabber, title, optional message and a scrolling body; drag down to close.
class AppSheetFrame extends StatefulWidget {
  const AppSheetFrame({
    super.key,
    required this.title,
    this.message,
    required this.child,
  });

  /// Title case; also names the sheet for VoiceOver.
  final String title;

  /// One sentence-case line under the title, such as a tip or a warning.
  final String? message;
  final Widget child;

  @override
  State<AppSheetFrame> createState() => _AppSheetFrameState();
}

class _AppSheetFrameState extends State<AppSheetFrame>
    with SingleTickerProviderStateMixin {
  // How far the sheet has been dragged down, in pixels.
  late final AnimationController _drag = AnimationController.unbounded(
    vsync: this,
  );
  final _sheetKey = GlobalKey();

  bool get _closing {
    final route = ModalRoute.of(context);
    return route is _AppSheetRoute<Object?> && route.closing;
  }

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  void _close() => closeAppSheet<Object?>(context);

  void _onDragUpdate(DragUpdateDetails details) {
    if (_closing) return;
    _drag.value = math.max(0, _drag.value + (details.primaryDelta ?? 0));
  }

  void _onDragEnd(DragEndDetails details) {
    if (_closing) return;
    final height = _sheetKey.currentContext?.size?.height ?? double.infinity;
    final velocity = details.primaryVelocity ?? 0;
    if (_drag.value > height * AppSheet.dismissFraction ||
        velocity > AppSheet.dismissVelocity) {
      _close();
    } else {
      _springBack();
    }
  }

  void _springBack() {
    if (_closing) return;
    _drag.animateTo(
      0,
      duration: AppMotion.reduced(context)
          ? Duration.zero
          : AppSheet.springBack,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final message = widget.message;
    return Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedBuilder(
        animation: _drag,
        builder: (context, child) =>
            Transform.translate(offset: Offset(0, _drag.value), child: child),
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: widget.title,
          onDismiss: _close,
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: _onDragUpdate,
            onVerticalDragEnd: _onDragEnd,
            onVerticalDragCancel: _springBack,
            child: Container(
              key: _sheetKey,
              constraints: BoxConstraints(
                maxHeight: media.size.height * AppSheet.maxHeightFraction,
              ),
              decoration: BoxDecoration(
                color: AppColors.raisedBackground.resolveFrom(context),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.sheet),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadow.resolveFrom(context),
                    blurRadius: AppTabBar.shadowBlur,
                  ),
                ],
              ),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg + media.padding.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Grabber(),
                  Padding(
                    padding: EdgeInsets.only(
                      top: AppSpacing.xs,
                      bottom: message == null ? AppSpacing.lg : AppSpacing.xs,
                    ),
                    child: ExcludeSemantics(
                      child: Text(widget.title, style: AppText.title3(context)),
                    ),
                  ),
                  if (message != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                      child: Text(
                        message,
                        style: AppText.subheadline(context).copyWith(
                          color: AppColors.secondaryText.resolveFrom(context),
                        ),
                      ),
                    ),
                  Flexible(child: SingleChildScrollView(child: widget.child)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Grabber extends StatelessWidget {
  const _Grabber();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Center(
        child: Container(
          width: AppSheet.grabberWidth,
          height: AppSheet.grabberHeight,
          decoration: BoxDecoration(
            color: AppColors.grabber.resolveFrom(context),
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
        ),
      ),
    );
  }
}

/// Lays tiles out two to a row of equal height; one column at large text sizes or for a single tile.
class AppSheetTileGrid extends StatelessWidget {
  const AppSheetTileGrid({super.key, required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    final oneColumn =
        tiles.length < 2 ||
        MediaQuery.textScalerOf(context).scale(1) > AppSheet.oneColumnTextScale;
    final columns = oneColumn ? 1 : 2;
    return Column(
      children: [
        for (var row = 0; row * columns < tiles.length; row++)
          Padding(
            padding: EdgeInsets.only(top: row == 0 ? 0 : AppSpacing.md),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    if (c > 0) const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: row * columns + c < tiles.length
                          ? tiles[row * columns + c]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Rounded tile with a literal icon (or [art]) and a title-case label; a selected tile is tinted and ticked.
class AppSheetTile extends StatelessWidget {
  const AppSheetTile({
    super.key,
    required this.label,
    this.icon,
    this.art,
    this.selected = false,
    required this.onTap,
  }) : assert((icon == null) != (art == null), 'Give an icon or art.');

  final String label;
  final IconData? icon;

  /// Drawn in place of an icon, such as a clothing silhouette; sized by the caller.
  final Widget? art;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final accent = AppColors.accent.resolveFrom(context);
    final foreground = selected
        ? accent
        : AppColors.primaryText.resolveFrom(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(AppSizes.minTapTarget),
        onPressed: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSheet.tileMinHeight),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: (selected ? AppColors.accentTint : AppColors.chipBackground)
                .resolveFrom(context),
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(
              color: selected ? accent : accent.withValues(alpha: 0),
              width: AppSheet.selectedBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  art ??
                      Icon(
                        icon,
                        size: scaler.scale(AppIconSize.tile),
                        color: foreground,
                      ),
                  const Spacer(),
                  if (selected)
                    Icon(
                      CupertinoIcons.checkmark_circle_fill,
                      size: scaler.scale(AppIconSize.tick),
                      color: accent,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                label,
                style: AppText.headline(context).copyWith(color: foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-width sheet action; [destructive] fills it red for actions that can't be undone.
class AppSheetButton extends StatelessWidget {
  const AppSheetButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.destructive = false,
  });

  /// Title case, such as "Delete" or "Cancel".
  final String label;
  final VoidCallback onPressed;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(AppSizes.minTapTarget),
        onPressed: onPressed,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSheet.buttonMinHeight,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color:
                (destructive ? AppColors.destructive : AppColors.chipBackground)
                    .resolveFrom(context),
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppText.headline(context).copyWith(
              color:
                  (destructive
                          ? AppColors.onDestructive
                          : AppColors.primaryText)
                      .resolveFrom(context),
            ),
          ),
        ),
      ),
    );
  }
}
