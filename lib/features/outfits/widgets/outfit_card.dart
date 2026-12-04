import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/features/outfits/outfit_preview_models.dart';
import 'package:outfit_app/features/outfits/widgets/piece_art.dart';

/// The outfit as a head-to-toe stack, so it reads like someone wearing it.
class OutfitCard extends StatelessWidget {
  const OutfitCard({super.key, required this.outfit});

  final SampleOutfit outfit;

  @override
  Widget build(BuildContext context) {
    final pieces = outfit.piecesInBodyOrder;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.cardBackground.resolveFrom(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        children: [
          for (var i = 0; i < pieces.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.xs),
            PieceRow(piece: pieces[i]),
          ],
        ],
      ),
    );
  }
}

class PieceRow extends StatelessWidget {
  const PieceRow({super.key, required this.piece});

  final SamplePiece piece;

  static double artHeightFor(PieceSlot slot) => switch (slot) {
    PieceSlot.outerwear || PieceSlot.top => 100,
    PieceSlot.bottom => 116,
    PieceSlot.shoes || PieceSlot.accessory => 64,
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '${piece.slot.label}: ${piece.name}',
      child: Row(
        children: [
          PieceArt(
            shape: piece.shape,
            color: piece.color,
            height: artHeightFor(piece.slot),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(piece.name, style: AppText.headline(context)),
                const SizedBox(height: AppSpacing.xxs),
                Text(piece.slot.label, style: AppText.footnote(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
