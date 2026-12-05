import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:outfit_app/app/theme.dart';

/// Full-page colour behind the outfit card: tints toward Save (right) or Skip (left) as it is dragged.
class SwipeWash extends StatelessWidget {
  const SwipeWash({super.key, required this.progress});

  /// -1 (skip) .. 0 (at rest) .. 1 (save), reaching ±1 at the commit threshold.
  final ValueListenable<double> progress;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: ValueListenableBuilder<double>(
          valueListenable: progress,
          builder: (context, p, _) {
            if (p == 0) return const SizedBox.expand();
            final save = p > 0;
            final amount = p.abs().clamp(0.0, 1.0);
            final wash = (save ? AppColors.saveWash : AppColors.skipWash)
                .resolveFrom(context);
            return ColoredBox(
              color: wash.withValues(alpha: wash.a * amount),
              child: CustomSingleChildLayout(
                delegate: _BesideCard(progress: p),
                child: _Label(save: save, amount: amount),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Keeps the label just outside the card's moving edge, never off screen.
class _BesideCard extends SingleChildLayoutDelegate {
  const _BesideCard({required this.progress});

  final double progress;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    const margin = AppOutfitCard.sideMargin;
    final threshold = (size.width - margin * 2) * AppOutfitCard.commitFraction;
    final shift = progress * threshold;
    final y = (size.height - childSize.height) / 2;
    if (progress > 0) {
      final edge = margin + shift - AppSpacing.sm;
      return Offset(math.max(AppSpacing.sm, edge - childSize.width), y);
    }
    final edge = size.width - margin + shift + AppSpacing.sm;
    return Offset(
      math.min(size.width - AppSpacing.sm - childSize.width, edge),
      y,
    );
  }

  @override
  bool shouldRelayout(_BesideCard oldDelegate) =>
      oldDelegate.progress != progress;
}

class _Label extends StatelessWidget {
  const _Label({required this.save, required this.amount});

  final bool save;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final color = (save ? AppColors.saved : AppColors.skip).resolveFrom(
      context,
    );
    final shown =
        ((amount - AppSwipeWash.labelStart) / (1 - AppSwipeWash.labelStart))
            .clamp(0.0, 1.0);
    return Opacity(
      opacity: shown,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: AppSwipeWash.maxTextScale,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              save
                  ? CupertinoIcons.heart_fill
                  : CupertinoIcons.forward_end_fill,
              size: AppIconSize.wash,
              color: color,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              save ? 'Save' : 'Skip',
              maxLines: 1,
              softWrap: false,
              style: AppText.title1(context).copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
