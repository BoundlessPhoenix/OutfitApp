import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/add_piece_button.dart';
import 'package:outfit_app/app/widgets/empty_state.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_actions.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// Outfits' empty state: plain text saying what to add for a first outfit.
class OutfitNeedsSliver extends ConsumerWidget {
  const OutfitNeedsSliver({super.key});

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
      detail: OutfitNeeds(firstChoice: outfitNeedsFirstChoice(owned)),
      action: AddPieceButton(onPressed: () => openAddPiece(context)),
    );
  }
}

/// What to add besides a dress, given the categories already owned.
String outfitNeedsFirstChoice(Set<ClothingCategory> owned) {
  final hasTop = owned.contains(ClothingCategory.top);
  final hasBottoms = owned.contains(ClothingCategory.bottom);
  if (hasTop && !hasBottoms) return 'Add bottoms';
  if (hasBottoms && !hasTop) return 'Add a top';
  return 'Add a top and bottoms';
}

/// "[firstChoice]" / "or" / "a dress", centred; read aloud as one sentence.
class OutfitNeeds extends StatelessWidget {
  const OutfitNeeds({super.key, required this.firstChoice});

  static const dress = 'a dress';

  final String firstChoice;

  @override
  Widget build(BuildContext context) {
    final line = AppText.body(context);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$firstChoice, or $dress',
      child: Column(
        children: [
          Text(firstChoice, textAlign: TextAlign.center, style: line),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Text(
              'or',
              textAlign: TextAlign.center,
              style: AppText.subheadline(
                context,
              ).copyWith(color: AppColors.secondaryText.resolveFrom(context)),
            ),
          ),
          Text(dress, textAlign: TextAlign.center, style: line),
        ],
      ),
    );
  }
}
