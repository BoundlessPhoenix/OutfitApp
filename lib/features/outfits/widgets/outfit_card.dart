import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/outfits/outfit_view.dart';
import 'package:outfit_app/features/outfits/widgets/piece_image.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// The outfit as a head-to-toe stack, always [size], with the pictures scaled to fit.
class OutfitCard extends StatelessWidget {
  const OutfitCard({
    super.key,
    required this.outfit,
    required this.size,
    this.labels = 0,
  });

  final OutfitView outfit;
  final Size size;

  /// 0 shows pictures only; 1 slides them left and shows each piece's category.
  final double labels;

  static const double padding = AppSpacing.md;
  static const double gap = AppSpacing.sm;

  /// The tallest outfits the generator can make: top and bottoms, or a dress, plus every extra.
  static const List<List<ClothingCategory>> _largestOutfits = [
    [
      ClothingCategory.outerwear,
      ClothingCategory.top,
      ClothingCategory.bottom,
      ClothingCategory.shoes,
      ClothingCategory.accessory,
    ],
    [
      ClothingCategory.outerwear,
      ClothingCategory.dress,
      ClothingCategory.shoes,
      ClothingCategory.accessory,
    ],
  ];

  /// Shortest card that still shows any outfit's pictures at the floor.
  static double get minHeight => _largestOutfits
      .map(
        (categories) =>
            padding * 2 +
            gap * (categories.length - 1) +
            _weight(categories) * AppOutfitCard.minArtUnit,
      )
      .reduce(math.max);

  static double _weight(Iterable<ClothingCategory> categories) =>
      categories.fold<double>(0, (sum, c) => sum + PieceRow.weightFor(c));

  /// Picture scale that fits [outfit] into [height], capped by the token limit.
  static double artUnitFor(OutfitView outfit, double height) {
    final pieces = outfit.pieces;
    final weight = _weight(pieces.map((p) => p.category));
    final free = height - padding * 2 - gap * (pieces.length - 1);
    return math.max(0, math.min(free / weight, AppOutfitCard.maxArtUnit));
  }

  /// Each piece's picture box on a card of [size], in body order.
  static List<Size> pictureSizes(OutfitView outfit, Size size) {
    final width = (size.width - padding * 2) * AppOutfitCard.tileWidthFraction;
    final artUnit = artUnitFor(outfit, size.height);
    return [
      for (final piece in outfit.pieces)
        // Whole pixels, so rounding never makes the card scroll and steal vertical drags.
        Size(
          width,
          (PieceRow.weightFor(piece.category) * artUnit).floorToDouble(),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final pieces = outfit.pieces;
    final inner = size.width - padding * 2;
    final pictures = pictureSizes(outfit, size);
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
      // Pictures always fit; only labels at very large text can scroll inside the card.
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
                  picture: pictures[i],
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
    required this.picture,
    required this.labels,
  });

  final ClothingItem piece;
  final double innerWidth;
  final Size picture;
  final double labels;

  /// Relative picture height per category: trousers are long, shoes are short, a dress is both.
  static double weightFor(ClothingCategory category) => switch (category) {
    ClothingCategory.outerwear || ClothingCategory.top => 100,
    ClothingCategory.dress => 216,
    ClothingCategory.bottom => 116,
    ClothingCategory.shoes || ClothingCategory.accessory => 64,
  };

  @override
  Widget build(BuildContext context) {
    final centreShift = (innerWidth - picture.width) / 2 * (1 - labels);
    final label = piece.category.label;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: label,
      child: Row(
        children: [
          Transform.translate(
            offset: Offset(centreShift, 0),
            child: PieceImage(item: piece, size: picture),
          ),
          if (labels > 0) ...[
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Opacity(
                opacity: labels,
                child: Transform.translate(
                  offset: Offset(AppOutfitCard.labelSlide * (1 - labels), 0),
                  child: Text(label, style: AppText.headline(context)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
