import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/cutout_image.dart';
import 'package:outfit_app/app/widgets/piece_art.dart';
import 'package:outfit_app/app/widgets/piece_surface.dart';
import 'package:outfit_app/app/widgets/warning_mark.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';

/// A piece's cutout on a rounded card, marked when it needs a type; fills its grid cell.
class PieceTile extends ConsumerWidget {
  const PieceTile({super.key, required this.item, required this.onPressed});

  final ClothingItem item;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final untyped = item.type == null;
    return _GridButton(
      label: untyped
          ? '${item.category.label}, needs a type'
          : item.displayLabel,
      onPressed: onPressed,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CutoutImage(
            image: ref.watch(pieceImageProvider)(item.thumbnailPath),
            errorBuilder: (context, error, stack) => PieceArt(
              shape: item.category.shape,
              color: AppColors.secondaryText.resolveFrom(context),
              width: double.infinity,
              height: double.infinity,
              tile: false,
            ),
          ),
          if (untyped)
            PositionedDirectional(
              top: 0,
              end: 0,
              // Resolved out here: the surface's own content uses light-mode colours.
              child: WarningMark(
                ring: AppColors.pieceSurface.resolveFrom(context),
              ),
            ),
        ],
      ),
    );
  }
}

/// The grid's first cell: the screen's one way to add a piece.
class AddPieceTile extends StatelessWidget {
  const AddPieceTile({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent.resolveFrom(context);
    return _GridButton(
      label: 'Add a Piece',
      onPressed: onPressed,
      tinted: true,
      // Scales down rather than overflowing at very large text.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.plus,
              size: MediaQuery.textScalerOf(context).scale(AppIconSize.tile),
              color: accent,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Add a Piece',
              textAlign: TextAlign.center,
              style: AppText.subheadline(context)
                  .copyWith(color: accent, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridButton extends StatelessWidget {
  const _GridButton({
    required this.label,
    required this.onPressed,
    required this.child,
    this.tinted = false,
  });

  final String label;
  final VoidCallback onPressed;
  final Widget child;
  final bool tinted;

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
        child: SizedBox.expand(
          child: tinted
              ? Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.accentTint.resolveFrom(context),
                    borderRadius: BorderRadius.circular(AppRadius.tile),
                  ),
                  child: Center(child: child),
                )
              : PieceSurface(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  radius: AppRadius.tile,
                  child: Center(child: child),
                ),
        ),
      ),
    );
  }
}
