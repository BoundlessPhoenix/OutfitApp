import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/features/outfits/outfit_preview_models.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';

enum SwipeChoice { save, skip }

/// Swipeable outfit card: right saves, left skips, tap shows piece names.
class OutfitDeck extends StatefulWidget {
  const OutfitDeck({
    super.key,
    required this.outfit,
    required this.nextOutfit,
    required this.onSwiped,
  });

  final SampleOutfit outfit;

  /// Revealed underneath while the current card is dragged away.
  final SampleOutfit nextOutfit;
  final ValueChanged<SwipeChoice> onSwiped;

  static const saveAction = CustomSemanticsAction(label: 'Save outfit');
  static const skipAction = CustomSemanticsAction(label: 'Another idea');

  @override
  State<OutfitDeck> createState() => _OutfitDeckState();
}

class _OutfitDeckState extends State<OutfitDeck> with TickerProviderStateMixin {
  late final AnimationController _swipe = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _labels = AnimationController(
    vsync: this,
    duration: AppOutfitCard.labelToggle,
  );
  late final CurvedAnimation _labelCurve = CurvedAnimation(
    parent: _labels,
    curve: Curves.easeInOut,
  );
  late final AnimationController _toast = AnimationController(
    vsync: this,
    duration: AppOutfitCard.toast,
  );
  late final Animation<double> _toastOpacity = _toast.drive(
    TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 10),
      TweenSequenceItem(tween: ConstantTween(1), weight: 70),
      TweenSequenceItem(tween: Tween(begin: 1, end: 0), weight: 20),
    ]),
  );

  double _cardWidth = 1;
  bool _committing = false;
  bool _pastThreshold = false;

  double get _threshold => _cardWidth * AppOutfitCard.commitFraction;

  Duration _motion(Duration d) =>
      AppMotion.reduced(context) ? Duration.zero : d;

  @override
  void didUpdateWidget(OutfitDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new outfit (e.g. another occasion) starts as pictures only.
    if (!identical(oldWidget.outfit, widget.outfit)) _labels.value = 0;
  }

  @override
  void dispose() {
    _labelCurve.dispose();
    _swipe.dispose();
    _labels.dispose();
    _toast.dispose();
    super.dispose();
  }

  void _toggleLabels() {
    if (_committing) return;
    _labels.duration = _motion(AppOutfitCard.labelToggle);
    _labels.isForwardOrCompleted ? _labels.reverse() : _labels.forward();
  }

  void _onDragStart(DragStartDetails _) {
    if (!_committing) _swipe.stop();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (_committing) return;
    _swipe.value += details.primaryDelta ?? details.delta.dx;
    final past = _swipe.value.abs() >= _threshold;
    if (past && !_pastThreshold) HapticFeedback.selectionClick();
    _pastThreshold = past;
  }

  void _onDragEnd(DragEndDetails details) {
    if (_committing) return;
    final dx = _swipe.value;
    final velocity = details.primaryVelocity ?? 0;
    final flung =
        velocity.abs() >= AppOutfitCard.flingVelocity &&
        velocity.sign == dx.sign;
    if (dx.abs() >= _threshold || flung) {
      _commit(dx > 0 ? SwipeChoice.save : SwipeChoice.skip);
    } else {
      _settle();
    }
  }

  void _settle() {
    if (_committing) return;
    _pastThreshold = false;
    _swipe.animateTo(
      0,
      duration: _motion(AppOutfitCard.settle),
      curve: Curves.easeOutBack,
    );
  }

  Future<void> _commit(SwipeChoice choice) async {
    if (_committing) return;
    _committing = true;
    unawaited(HapticFeedback.lightImpact());
    final direction = choice == SwipeChoice.save ? 1 : -1;
    await _swipe.animateTo(
      direction * _cardWidth * AppOutfitCard.flyOffFraction,
      duration: _motion(AppOutfitCard.flyOff),
      curve: Curves.easeOut,
    );
    if (!mounted) return;
    if (choice == SwipeChoice.save) _toast.forward(from: 0);
    widget.onSwiped(choice);
    _labels.value = 0;
    _swipe.value = 0;
    _committing = false;
    _pastThreshold = false;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _cardWidth = constraints.maxWidth - AppSpacing.lg * 2;
        final cardHeight = constraints.maxHeight - AppSpacing.sm * 2;
        return AnimatedBuilder(
          animation: Listenable.merge([_swipe, _labelCurve, _toast]),
          builder: (context, _) => _buildDeck(context, cardHeight),
        );
      },
    );
  }

  Widget _buildDeck(BuildContext context, double cardHeight) {
    final dx = _swipe.value;
    final moving = dx != 0;
    final progress = (dx.abs() / _threshold).clamp(0.0, 1.0);
    final labels = _labelCurve.value;
    final shown = _labels.isForwardOrCompleted;
    return SingleChildScrollView(
      // Unclipped while swiping so the tilted card can leave the screen.
      clipBehavior: moving ? Clip.none : Clip.hardEdge,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: cardHeight),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (moving)
              IgnorePointer(
                child: ExcludeSemantics(
                  child: Transform.scale(
                    scale:
                        AppOutfitCard.backCardScale +
                        (1 - AppOutfitCard.backCardScale) * progress,
                    child: OutfitCard(
                      outfit: widget.nextOutfit,
                      width: _cardWidth,
                      artUnit: OutfitCard.artUnitFor(
                        widget.nextOutfit,
                        cardHeight,
                      ),
                      labels: labels,
                    ),
                  ),
                ),
              ),
            Semantics(
              container: true,
              label: 'Outfit idea',
              onTap: _toggleLabels,
              onTapHint: shown ? 'Hide names' : 'Show names',
              customSemanticsActions: {
                OutfitDeck.saveAction: () => _commit(SwipeChoice.save),
                OutfitDeck.skipAction: () => _commit(SwipeChoice.skip),
              },
              child: GestureDetector(
                excludeFromSemantics: true,
                behavior: HitTestBehavior.opaque,
                onTap: _toggleLabels,
                onHorizontalDragStart: _onDragStart,
                onHorizontalDragUpdate: _onDragUpdate,
                onHorizontalDragEnd: _onDragEnd,
                onHorizontalDragCancel: _settle,
                child: Transform.translate(
                  offset: Offset(dx, 0),
                  child: Transform.rotate(
                    angle: dx / _cardWidth * AppOutfitCard.maxRotation,
                    child: Stack(
                      children: [
                        OutfitCard(
                          outfit: widget.outfit,
                          width: _cardWidth,
                          artUnit: OutfitCard.artUnitFor(
                            widget.outfit,
                            cardHeight,
                          ),
                          labels: labels,
                        ),
                        if (dx > 0)
                          Positioned(
                            top: AppSpacing.lg,
                            left: AppSpacing.lg,
                            child: _Stamp.save(opacity: progress),
                          ),
                        if (dx < 0)
                          Positioned(
                            top: AppSpacing.lg,
                            right: AppSpacing.lg,
                            child: _Stamp.skip(opacity: progress),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_toast.isAnimating)
              Positioned(
                top: AppSpacing.lg,
                child: _SavedToast(opacity: _toastOpacity.value),
              ),
          ],
        ),
      ),
    );
  }
}

/// Tilted label that fades in as the card is dragged toward a choice.
class _Stamp extends StatelessWidget {
  const _Stamp.save({required this.opacity})
    : label = 'Save',
      icon = CupertinoIcons.heart_fill,
      tilt = -AppOutfitCard.stampTilt,
      color = AppColors.saved;

  const _Stamp.skip({required this.opacity})
    : label = 'Next',
      icon = CupertinoIcons.arrow_turn_up_left,
      tilt = AppOutfitCard.stampTilt,
      color = AppOutfitCard.skip;

  final double opacity;
  final String label;
  final IconData icon;
  final double tilt;
  final CupertinoDynamicColor color;

  @override
  Widget build(BuildContext context) {
    final resolved = color.resolveFrom(context);
    final style = AppText.title3(context).copyWith(color: resolved);
    return ExcludeSemantics(
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: tilt,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.cardBackground.resolveFrom(context),
              border: Border.all(
                color: resolved,
                width: AppOutfitCard.stampBorder,
              ),
              borderRadius: BorderRadius.circular(AppRadius.tile),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: resolved,
                  size: MediaQuery.textScalerOf(context)
                      .scale(AppIconSize.stamp),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(label, style: style),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Brief "Saved" confirmation, announced to VoiceOver as a live region.
class _SavedToast extends StatelessWidget {
  const _SavedToast({required this.opacity});

  final double opacity;

  @override
  Widget build(BuildContext context) {
    final foreground = AppOutfitCard.toastText.resolveFrom(context);
    return IgnorePointer(
      child: Semantics(
        liveRegion: true,
        label: 'Saved',
        excludeSemantics: true,
        child: Opacity(
          opacity: opacity,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppOutfitCard.toastBackground.resolveFrom(context),
              borderRadius: BorderRadius.circular(AppRadius.chip),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  CupertinoIcons.heart_fill,
                  color: AppColors.saved.resolveFrom(context),
                  size: MediaQuery.textScalerOf(context)
                      .scale(AppIconSize.inline),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Saved',
                  style: AppText.headline(context).copyWith(color: foreground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
