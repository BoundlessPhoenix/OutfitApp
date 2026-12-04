import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/features/outfits/outfit_preview_models.dart';
import 'package:outfit_app/features/outfits/widgets/piece_art.dart';

/// The outfit as a head-to-toe stack, so it reads like someone wearing it.
class OutfitCard extends StatelessWidget {
  const OutfitCard({
    super.key,
    required this.outfit,
    required this.width,
    required this.artUnit,
    this.labels = 0,
  });

  final SampleOutfit outfit;
  final double width;
  final double artUnit;

  /// 0 shows pictures only; 1 slides them left and shows each piece's name.
  final double labels;

  static const double padding = AppSpacing.md;
  static const double gap = AppSpacing.sm;

  /// Art scale that makes [outfit] fill [height], within the token limits.
  static double artUnitFor(SampleOutfit outfit, double height) {
    final pieces = outfit.pieces;
    final weight = pieces.fold<double>(
      0,
      (sum, p) => sum + PieceRow.weightFor(p.slot),
    );
    final free = height - padding * 2 - gap * (pieces.length - 1);
    return (free / weight).clamp(
      AppOutfitCard.minArtUnit,
      AppOutfitCard.maxArtUnit,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pieces = outfit.piecesInBodyOrder;
    final inner = width - padding * 2;
    return Container(
      width: width,
      padding: const EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: AppColors.cardBackground.resolveFrom(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: [
          BoxShadow(
            color: AppOutfitCard.shadow.resolveFrom(context),
            blurRadius: AppSpacing.lg,
            offset: const Offset(0, AppSpacing.xs),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
              height: weightFor(piece.slot) * artUnit,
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
