import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/cutout_image.dart';
import 'package:outfit_app/app/widgets/piece_art.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';

/// A piece's cutout decoded at its box's pixel size; a missing file shows the category silhouette.
class PieceImage extends ConsumerWidget {
  const PieceImage({
    super.key,
    required this.item,
    required this.size,
    this.thumbnail = false,
  });

  final ClothingItem item;
  final Size size;

  /// Decodes the small copy, for boxes well under its size.
  final bool thumbnail;

  /// The decode key for [item] in a box of [size]; precaching must use the same one.
  static ImageProvider<Object> providerFor(
    ImageProvider<Object> Function(String) resolve,
    ClothingItem item,
    Size size,
    double devicePixelRatio, {
    bool thumbnail = false,
  }) => ResizeImage(
    resolve(thumbnail ? item.thumbnailPath : item.imagePath),
    width: math.max(1, (size.width * devicePixelRatio).round()),
    height: math.max(1, (size.height * devicePixelRatio).round()),
    policy: ResizeImagePolicy.fit,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox.fromSize(
      size: size,
      child: CutoutImage(
        image: providerFor(
          ref.watch(pieceImageProvider),
          item,
          size,
          MediaQuery.devicePixelRatioOf(context),
          thumbnail: thumbnail,
        ),
        errorBuilder: (context, error, stack) => PieceArt(
          shape: item.category.shape,
          color: AppColors.secondaryText.resolveFrom(context),
          width: size.width,
          height: size.height,
          tile: false,
        ),
      ),
    );
  }
}
