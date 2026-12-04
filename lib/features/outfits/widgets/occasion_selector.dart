import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/features/outfits/outfit_preview_models.dart';

/// Pill showing the current occasion; tapping it opens the occasion sheet.
class OccasionSelector extends StatelessWidget {
  const OccasionSelector({
    super.key,
    required this.occasion,
    required this.onPressed,
  });

  final SampleOccasion occasion;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final secondary = AppColors.secondaryText.resolveFrom(context);
    return Semantics(
      container: true,
      label: 'Occasion',
      hint: 'Opens the list of occasions',
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(AppSizes.minTapTarget),
        onPressed: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSizes.chipHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.chipBackground.resolveFrom(context),
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                occasion.icon,
                size: scaler.scale(AppIconSize.inline),
                color: secondary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  occasion.label,
                  style: AppText.subheadline(context).copyWith(
                    color: AppColors.primaryText.resolveFrom(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                CupertinoIcons.chevron_down,
                size: scaler.scale(AppIconSize.chevron),
                color: secondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet of occasion tiles with the current one highlighted; returns the chosen index.
Future<int?> showOccasionSheet(
  BuildContext context, {
  required List<SampleOccasion> occasions,
  required int selectedIndex,
}) {
  return Navigator.of(context, rootNavigator: true).push(
    _SheetRoute<int>(
      barrierColor: AppColors.scrim.resolveFrom(context),
      builder: (context) =>
          _OccasionSheet(occasions: occasions, selectedIndex: selectedIndex),
    ),
  );
}

/// Slides up from the bottom (fades under Reduce Motion); tap outside to close.
class _SheetRoute<T> extends PopupRoute<T> {
  _SheetRoute({required this.barrierColor, required this.builder});

  final WidgetBuilder builder;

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

class _OccasionSheet extends StatefulWidget {
  const _OccasionSheet({required this.occasions, required this.selectedIndex});

  final List<SampleOccasion> occasions;
  final int selectedIndex;

  @override
  State<_OccasionSheet> createState() => _OccasionSheetState();
}

class _OccasionSheetState extends State<_OccasionSheet>
    with SingleTickerProviderStateMixin {
  // How far the sheet has been dragged down, in pixels.
  late final AnimationController _drag = AnimationController.unbounded(
    vsync: this,
  );
  final _sheetKey = GlobalKey();
  bool _closing = false;

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  void _close([int? picked]) {
    if (_closing) return;
    _closing = true;
    Navigator.pop(context, picked);
  }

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
    final oneColumn = media.textScaler.scale(1) > AppSheet.oneColumnTextScale;
    final columns = oneColumn ? 1 : 2;
    final occasions = widget.occasions;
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
          label: 'Occasion',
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
                    padding: const EdgeInsets.only(
                      top: AppSpacing.xs,
                      bottom: AppSpacing.lg,
                    ),
                    child: ExcludeSemantics(
                      child: Text('Occasion', style: AppText.title3(context)),
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          for (
                            var row = 0;
                            row * columns < occasions.length;
                            row++
                          )
                            Padding(
                              padding: EdgeInsets.only(
                                top: row == 0 ? 0 : AppSpacing.md,
                              ),
                              child: IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (var c = 0; c < columns; c++) ...[
                                      if (c > 0)
                                        const SizedBox(width: AppSpacing.md),
                                      Expanded(
                                        child:
                                            row * columns + c < occasions.length
                                            ? _OccasionTile(
                                                occasion:
                                                    occasions[row * columns +
                                                        c],
                                                selected:
                                                    row * columns + c ==
                                                    widget.selectedIndex,
                                                onTap: () =>
                                                    _close(row * columns + c),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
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

/// Rounded tile with a literal icon and the occasion's name; the current one is tinted and ticked.
class _OccasionTile extends StatelessWidget {
  const _OccasionTile({
    required this.occasion,
    required this.selected,
    required this.onTap,
  });

  final SampleOccasion occasion;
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
      label: occasion.label,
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
                  Icon(
                    occasion.icon,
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
                occasion.label,
                style: AppText.headline(context).copyWith(color: foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
