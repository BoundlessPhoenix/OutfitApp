import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_sheet.dart';
import 'package:outfit_app/app/widgets/piece_art.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// Every category as a silhouette tile, three to a row; null [onSelected] disables it.
class CategoryPicker extends StatelessWidget {
  const CategoryPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final ClothingCategory? selected;
  final ValueChanged<ClothingCategory>? onSelected;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final columns = scale > AppSheet.oneColumnTextScale
        ? 1
        : scale > AppWardrobe.categoryTwoColumnScale
        ? 2
        : AppWardrobe.categoryColumns;
    const categories = ClothingCategory.values;
    return Semantics(
      container: true,
      label: 'Category',
      explicitChildNodes: true,
      child: Column(
        children: [
          for (var row = 0; row * columns < categories.length; row++)
            Padding(
              padding: EdgeInsets.only(top: row == 0 ? 0 : AppSpacing.sm),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var c = 0; c < columns; c++) ...[
                      if (c > 0) const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: row * columns + c < categories.length
                            ? _CategoryTile(
                                category: categories[row * columns + c],
                                selected:
                                    categories[row * columns + c] == selected,
                                onSelected: onSelected,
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
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.selected,
    required this.onSelected,
  });

  final ClothingCategory category;
  final bool selected;
  final ValueChanged<ClothingCategory>? onSelected;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final accent = AppColors.accent.resolveFrom(context);
    final ink = selected
        ? accent
        : AppColors.secondaryText.resolveFrom(context);
    final onTap = onSelected == null ? null : () => onSelected!(category);
    final art = scaler.scale(AppWardrobe.categoryArt);
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      enabled: onTap != null,
      label: category.label,
      excludeSemantics: true,
      onTap: onTap,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(AppSizes.minTapTarget),
        onPressed: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppWardrobe.categoryTileMinHeight,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: (selected ? AppColors.accentTint : AppColors.chipBackground)
                .resolveFrom(context),
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(
              color: selected ? accent : accent.withValues(alpha: 0),
              width: AppSheet.selectedBorder,
            ),
          ),
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PieceArt(
                      shape: category.shape,
                      color: ink,
                      width: art,
                      height: art,
                      tile: false,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      category.label,
                      textAlign: TextAlign.center,
                      style: AppText.subheadline(context).copyWith(
                        color: selected
                            ? accent
                            : AppColors.primaryText.resolveFrom(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              // The tick means colour isn't the only sign of the choice.
              if (selected)
                PositionedDirectional(
                  top: 0,
                  end: AppSpacing.xxs,
                  child: Icon(
                    CupertinoIcons.checkmark_circle_fill,
                    size: scaler.scale(AppIconSize.inline),
                    color: accent,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The category tiles in a sheet; returns the one tapped.
Future<ClothingCategory?> showCategorySheet(
  BuildContext context, {
  required ClothingCategory selected,
}) {
  return showAppSheet<ClothingCategory>(
    context,
    builder: (context) => AppSheetFrame(
      title: 'Category',
      child: CategoryPicker(
        selected: selected,
        onSelected: (category) => closeAppSheet(context, category),
      ),
    ),
  );
}
