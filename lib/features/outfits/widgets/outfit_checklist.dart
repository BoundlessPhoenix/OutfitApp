import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/add_piece_button.dart';
import 'package:outfit_app/app/widgets/empty_state.dart';
import 'package:outfit_app/app/widgets/piece_art.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_actions.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// Outfits' empty state: what an outfit needs, ticked off against the wardrobe.
class OutfitChecklistSliver extends ConsumerWidget {
  const OutfitChecklistSliver({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(
      wardrobeItemsProvider.select(
        (items) => {...?items.value?.map((item) => item.category)},
      ),
    );
    final hasTop = owned.contains(ClothingCategory.top);
    final hasBottoms = owned.contains(ClothingCategory.bottom);
    return EmptyStateSliver(
      title: hasTop || hasBottoms ? 'Almost There' : 'Add Your Clothes',
      message: hasTop
          ? 'Add bottoms or a dress to see outfits.'
          : hasBottoms
          ? 'Add a top or a dress to see outfits.'
          : 'Outfits need a top and bottoms, or a dress.',
      detail: OutfitChecklist(owned: owned),
      action: AddPieceButton(onPressed: () => openAddPiece(context)),
    );
  }
}

/// Top and Bottoms in one card, "or", then Dress; owned ones are ticked.
class OutfitChecklist extends StatelessWidget {
  const OutfitChecklist({super.key, required this.owned});

  final Set<ClothingCategory> owned;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Card(
          children: [
            for (final c in [ClothingCategory.top, ClothingCategory.bottom])
              ChecklistRow(category: c, owned: owned.contains(c)),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Text(
            'or',
            textAlign: TextAlign.center,
            style: AppText.subheadline(context)
                .copyWith(color: AppColors.secondaryText.resolveFrom(context)),
          ),
        ),
        _Card(
          children: [
            ChecklistRow(
              category: ClothingCategory.dress,
              owned: owned.contains(ClothingCategory.dress),
            ),
          ],
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground.resolveFrom(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, row) in children.indexed) ...[
            if (i > 0)
              Container(
                height: AppChecklist.separator,
                margin: const EdgeInsetsDirectional.only(
                  start: AppChecklist.separatorInset,
                ),
                color: AppColors.separator.resolveFrom(context),
              ),
            row,
          ],
        ],
      ),
    );
  }
}

/// A category's silhouette and name, with a tick once the wardrobe has one.
class ChecklistRow extends StatelessWidget {
  const ChecklistRow({super.key, required this.category, required this.owned});

  final ClothingCategory category;
  final bool owned;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final accent = AppColors.accent.resolveFrom(context);
    final secondary = AppColors.secondaryText.resolveFrom(context);
    final art = scaler.scale(AppChecklist.art);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '${category.label}, ${owned ? 'added' : 'not added yet'}',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppChecklist.rowMinHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              PieceArt(
                shape: category.shape,
                color: owned ? accent : secondary,
                width: art,
                height: art,
                tile: false,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(category.label, style: AppText.headline(context)),
              ),
              const SizedBox(width: AppSpacing.sm),
              // A tick or an empty ring, so colour isn't the only sign.
              Icon(
                owned
                    ? CupertinoIcons.checkmark_circle_fill
                    : CupertinoIcons.circle,
                size: scaler.scale(AppIconSize.standard),
                color: owned ? accent : secondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
