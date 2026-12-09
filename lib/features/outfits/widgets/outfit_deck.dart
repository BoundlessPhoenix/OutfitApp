import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/features/outfits/outfit_view.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/outfits/widgets/piece_image.dart';

enum SwipeChoice { save, skip }

/// Swipeable outfit card: right saves, left skips, tap shows piece labels.
class OutfitDeck extends ConsumerStatefulWidget {
  const OutfitDeck({
    super.key,
    required this.outfit,
    required this.onSwiped,
    this.next,
    this.swipeProgress,
  });

  final OutfitView outfit;

  /// Shown after the next swipe; its pictures are decoded ahead of time.
  final OutfitView? next;
  final ValueChanged<SwipeChoice> onSwiped;

  /// Receives -1 (skip) .. 1 (save) as the card is dragged, for the page wash.
  final ValueNotifier<double>? swipeProgress;

  /// Whether this app run's one-time swipe nudge has been used up.
  @visibleForTesting
  static bool nudged = false;

  static const saveAction = CustomSemanticsAction(label: 'Save Outfit');
  static const skipAction = CustomSemanticsAction(label: 'Another Idea');

  /// The card's fixed size in a deck area of [area]; never shorter than the art floor needs.
  static Size cardSizeFor(Size area) => Size(
    math.max(0, area.width - AppOutfitCard.sideMargin * 2),
    math.max(
      OutfitCard.minHeight,
      area.height - AppOutfitCard.verticalMargin * 2,
    ),
  );

  @override
  ConsumerState<OutfitDeck> createState() => _OutfitDeckState();
}

class _OutfitDeckState extends ConsumerState<OutfitDeck>
    with TickerProviderStateMixin {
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
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: AppOutfitCard.enter,
    value: 1,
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
  int _exitDirection = 0;
  (OutfitView, Size, double)? _precached;

  double get _threshold => _cardWidth * AppOutfitCard.commitFraction;

  Duration _motion(Duration d) =>
      AppMotion.reduced(context) ? Duration.zero : d;

  @override
  void initState() {
    super.initState();
    _swipe.addListener(_reportProgress);
    _enter.addListener(_reportProgress);
    WidgetsBinding.instance.addPostFrameCallback((_) => _nudge());
  }

  // Once per run, lean the card toward Save then Skip so the swipe is discoverable.
  void _nudge() {
    if (OutfitDeck.nudged || !mounted) return;
    OutfitDeck.nudged = true;
    if (AppMotion.reduced(context) || _committing || _swipe.value != 0) return;
    _swipe.animateWith(
      _NudgeSimulation(_cardWidth * AppOutfitCard.nudgeFraction),
    );
  }

  void _reportProgress() {
    final notifier = widget.swipeProgress;
    if (notifier == null) return;
    final dx = _swipe.value;
    // After a swipe the wash fades out while the next card fades in.
    notifier.value = dx == 0 && _enter.isAnimating
        ? _exitDirection * (1 - _enter.value)
        : (dx / _threshold).clamp(-1.0, 1.0);
  }

  @override
  void didUpdateWidget(OutfitDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A different outfit (e.g. after a wardrobe change) starts as pictures only.
    if (widget.outfit != oldWidget.outfit) _labels.value = 0;
  }

  // Decodes the next idea's pictures with the card's own keys, so a swipe never shows a blank card.
  void _precacheNext(Size card, double dpr) {
    final next = widget.next;
    if (next == null) return;
    final key = (next, card, dpr);
    if (key == _precached) return;
    _precached = key;
    final resolve = ref.read(pieceImageProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final sizes = OutfitCard.pictureSizes(next, card);
      for (final (i, piece) in next.pieces.indexed) {
        unawaited(
          precacheImage(
            PieceImage.providerFor(resolve, piece, sizes[i], dpr),
            context,
            // A missing file falls back to the silhouette on the card itself.
            onError: (error, stack) {},
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _labelCurve.dispose();
    _swipe.dispose();
    _labels.dispose();
    _toast.dispose();
    _enter.dispose();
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
    _exitDirection = direction;
    _enter.duration = _motion(AppOutfitCard.enter);
    _enter.forward(from: 0);
    _swipe.value = 0;
    _committing = false;
    _pastThreshold = false;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Sized by the screen alone, never the outfit; drags in the margins reach the tabs.
        final area = constraints.biggest;
        final card = OutfitDeck.cardSizeFor(area);
        _cardWidth = math.max(1, card.width);
        _precacheNext(card, MediaQuery.devicePixelRatioOf(context));
        final height = card.height + AppOutfitCard.verticalMargin * 2;
        final scrolls = height > area.height;
        return AnimatedBuilder(
          animation: Listenable.merge([_swipe, _labelCurve, _toast, _enter]),
          builder: (context, _) => Stack(
            alignment: Alignment.center,
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              // Too short for the art floor: scroll the card into view rather than shrink it.
              SingleChildScrollView(
                primary: false,
                clipBehavior: scrolls ? Clip.hardEdge : Clip.none,
                child: SizedBox(
                  width: area.width,
                  height: math.max(height, area.height),
                  child: Center(child: _buildCard(context, card)),
                ),
              ),
              if (_toast.isAnimating)
                Positioned(
                  top: AppSpacing.lg,
                  child: _SavedToast(opacity: _toastOpacity.value),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCard(BuildContext context, Size cardSize) {
    final dx = _swipe.value;
    final enter = Curves.easeOut.transform(_enter.value);
    final labels = _labelCurve.value;
    final shown = _labels.isForwardOrCompleted;
    return Semantics(
      container: true,
      label: 'Outfit idea',
      onTap: _toggleLabels,
      onTapHint: shown ? 'Hide labels' : 'Show labels',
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
            child: Opacity(
              opacity: enter,
              child: Transform.scale(
                scale:
                    AppOutfitCard.backCardScale +
                    (1 - AppOutfitCard.backCardScale) * enter,
                child: OutfitCard(
                  outfit: widget.outfit,
                  size: cardSize,
                  labels: labels,
                ),
              ),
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
    final foreground = AppColors.primaryText.resolveFrom(context);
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
              color: AppColors.raisedBackground.resolveFrom(context),
              borderRadius: BorderRadius.circular(AppRadius.chip),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadow.resolveFrom(context),
                  blurRadius: AppSpacing.lg,
                  offset: const Offset(0, AppSpacing.xs),
                ),
              ],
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

/// Rest, lean right, swing left, settle: one gentle pass over the save and skip directions.
class _NudgeSimulation extends Simulation {
  _NudgeSimulation(this.distance);

  final double distance;

  static double _s(Duration d) =>
      d.inMicroseconds / Duration.microsecondsPerSecond;

  static final List<(double, double)> _keys = () {
    final hold = _s(AppOutfitCard.nudgeDelay);
    final leg = _s(AppOutfitCard.nudgeLeg);
    final swing = _s(AppOutfitCard.nudgeSwing);
    return [
      (0.0, 0.0),
      (hold, 0.0),
      (hold + leg, 1.0),
      (hold + leg + swing, -1.0),
      (hold + leg * 2 + swing, 0.0),
    ];
  }();

  @override
  double x(double time) {
    for (var i = 1; i < _keys.length; i++) {
      final (t1, v1) = _keys[i];
      if (time <= t1) {
        final (t0, v0) = _keys[i - 1];
        final f = Curves.easeInOut.transform((time - t0) / (t1 - t0));
        return distance * (v0 + (v1 - v0) * f);
      }
    }
    return 0;
  }

  @override
  double dx(double time) => (x(time + 0.001) - x(time - 0.001)) / 0.002;

  @override
  bool isDone(double time) => time >= _keys.last.$1;
}
