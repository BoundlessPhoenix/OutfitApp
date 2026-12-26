import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/add_piece_button.dart';
import 'package:outfit_app/app/widgets/empty_state.dart';
import 'package:outfit_app/app/widgets/tab_page.dart';
import 'package:outfit_app/app/widgets/warning_mark.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_actions.dart';
import 'package:outfit_app/features/wardrobe/widgets/piece_tile.dart';

/// Add a Piece in its own row, then every piece as cutouts grouped by category.
class WardrobeScreen extends ConsumerWidget {
  const WardrobeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(wardrobeItemsProvider);
    final list = items.value;
    return TabPage(
      title: 'Wardrobe',
      slivers: [
        if (list != null && list.isNotEmpty)
          _Grid(items: list)
        else if (list != null)
          EmptyStateSliver(
            icon: CupertinoIcons.square_grid_2x2,
            title: 'Your Wardrobe Is Empty',
            message: 'Add a few pieces and we\'ll start pairing them.',
            action: AddPieceButton(onPressed: () => openAddPiece(context)),
          )
        else if (items.hasError)
          const EmptyStateSliver(
            icon: CupertinoIcons.exclamationmark_triangle,
            title: "Your Wardrobe Didn't Open",
            message: 'Close the app and open it again.',
          ),
      ],
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.items});

  /// Already in category order, newest first within each.
  final List<ClothingItem> items;

  @override
  Widget build(BuildContext context) {
    final columns =
        MediaQuery.textScalerOf(context).scale(1) > AppWardrobe.largeTextScale
        ? AppWardrobe.largeTextGridColumns
        : AppWardrobe.gridColumns;
    final groups = groupByCategory(items);
    final delegate = SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      mainAxisSpacing: AppSpacing.sm,
      crossAxisSpacing: AppSpacing.sm,
    );
    return SliverSafeArea(
      top: false,
      sliver: SliverPadding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverGrid.list(
              gridDelegate: delegate,
              children: [AddPieceTile(onPressed: () => openAddPiece(context))],
            ),
            if (items.any((item) => item.type == null))
              const SliverToBoxAdapter(child: UntypedHint()),
            for (final group in groups) ...[
              const SliverToBoxAdapter(child: WardrobeGroupDivider()),
              SliverGrid.builder(
                gridDelegate: delegate,
                itemCount: group.length,
                itemBuilder: (context, index) {
                  final item = group[index];
                  return PieceTile(
                    key: ValueKey(item.id),
                    item: item,
                    onPressed: () => context.push(AppRoutes.piece(item.id)),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Runs of one category from [items], in their order; never an empty run.
List<List<ClothingItem>> groupByCategory(List<ClothingItem> items) {
  final groups = <List<ClothingItem>>[];
  for (final item in items) {
    if (groups.isEmpty || groups.last.first.category != item.category) {
      groups.add([item]);
    } else {
      groups.last.add(item);
    }
  }
  return groups;
}

/// Plain text under Add a Piece saying what the marks mean; nothing in it is tappable.
class UntypedHint extends StatelessWidget {
  const UntypedHint({super.key});

  @override
  Widget build(BuildContext context) {
    final style = AppText.subheadline(context)
        .copyWith(color: AppColors.secondaryText.resolveFrom(context));
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Semantics(
        container: true,
        excludeSemantics: true,
        label: "Pieces that need a type aren't used in outfits yet. Tap one to choose its type.",
        child: Text.rich(
          TextSpan(
            style: style,
            children: [
              const TextSpan(text: 'Pieces marked '),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: WarningMark(size: style.fontSize!),
              ),
              const TextSpan(
                text:
                    " aren't used in outfits yet. Tap one to choose its type.",
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thin line above each category's rows.
class WardrobeGroupDivider extends StatelessWidget {
  const WardrobeGroupDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppWardrobe.groupGap),
      child: Container(
        height: AppWardrobe.groupDivider,
        color: AppColors.separator.resolveFrom(context),
      ),
    );
  }
}
