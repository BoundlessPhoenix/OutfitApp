import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/features/outfits/outfit_preview_models.dart';
import 'package:outfit_app/features/outfits/widgets/piece_art.dart';

/// The outfit as a head-to-toe stack, always [size], with the art scaled to fit.
class OutfitCard extends StatelessWidget {
  const OutfitCard({
    super.key,
    required this.outfit,
    required this.size,
    this.labels = 0,
  });

  final SampleOutfit outfit;
  final Size size;

  /// 0 shows pictures only; 1 slides them left and shows each piece's name.
  final double labels;

  static const double padding = AppSpacing.md;
  static const double gap = AppSpacing.sm;

  /// Shortest card that still shows any outfit's art at the floor.
  static double get minHeight {
    const slots = PieceSlot.values;
    final weight = slots.fold<double>(
      0,
      (sum, s) => sum + PieceRow.weightFor(s),
    );
    return padding * 2 +
        gap * (slots.length - 1) +
        weight * AppOutfitCard.minArtUnit;
  }

  /// Art scale that fits [outfit] into [height], capped by the token limit.
  static double artUnitFor(SampleOutfit outfit, double height) {
    final pieces = outfit.pieces;
    final weight = pieces.fold<double>(
      0,
      (sum, p) => sum + PieceRow.weightFor(p.slot),
    );
    final free = height - padding * 2 - gap * (pieces.length - 1);
    return math.max(0, math.min(free / weight, AppOutfitCard.maxArtUnit));
  }

  @override
  Widget build(BuildContext context) {
    final pieces = outfit.piecesInBodyOrder;
    final inner = size.width - padding * 2;
    final artUnit = artUnitFor(outfit, size.height);
    return Container(
      width: size.width,
      height: size.height,
      padding: const EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: AppColors.cardBackground.resolveFrom(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.resolveFrom(context),
            blurRadius: AppSpacing.lg,
            offset: const Offset(0, AppSpacing.xs),
          ),
        ],
      ),
      // Pictures always fit; only names at very large text can scroll inside the card.
      child: SingleChildScrollView(
        primary: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, size.height - padding * 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < pieces.length; i++) ...[
                if (i > 0) const SizedBox(height: gap),
                PieceRow(
                  piece: pieces[i],
                  innerWidth: inner,
                  artUnit: artUnit,
                  labels: labels,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class PieceRow extends StatelessWidget {
  const PieceRow({
    super.key,
    required this.piece,
    required this.innerWidth,
    required this.artUnit,
    required this.labels,
  });

  final SamplePiece piece;
  final double innerWidth;
  final double artUnit;
  final double labels;

  /// Relative art height per slot: trousers are long, shoes are short.
  static double weightFor(PieceSlot slot) => switch (slot) {
    PieceSlot.outerwear || PieceSlot.top => 100,
    PieceSlot.bottom => 116,
    PieceSlot.shoes || PieceSlot.accessory => 64,
  };

  @override
  Widget build(BuildContext context) {
    final tileWidth = innerWidth * AppOutfitCard.tileWidthFraction;
    final centreShift = (innerWidth - tileWidth) / 2 * (1 - labels);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '${piece.slot.label}: ${piece.name}',
      child: Row(
        children: [
          Transform.translate(
            offset: Offset(centreShift, 0),
            child: PieceArt(
              shape: piece.shape,
              color: piece.color,
              width: tileWidth,
              // Whole pixels, so rounding never makes the card scroll and steal vertical drags.
              height: (weightFor(piece.slot) * artUnit).floorToDouble(),
            ),
          ),
          if (labels > 0) ...[
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Opacity(
                opacity: labels,
                child: Transform.translate(
                  offset: Offset(AppOutfitCard.labelSlide * (1 - labels), 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(piece.name, style: AppText.headline(context)),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(piece.slot.label, style: AppText.footnote(context)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
