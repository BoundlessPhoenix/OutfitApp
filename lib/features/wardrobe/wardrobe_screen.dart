import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/add_piece_button.dart';
import 'package:outfit_app/app/widgets/empty_state.dart';
import 'package:outfit_app/app/widgets/tab_page.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_actions.dart';
import 'package:outfit_app/features/wardrobe/widgets/piece_tile.dart';

/// Every piece as a grid of cutouts grouped by category, with Add a Piece first.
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
            title: 'Your wardrobe is empty',
            message: 'Add a few pieces and we\'ll start pairing them.',
            action: AddPieceButton(onPressed: () => openAddPiece(context)),
          )
        else if (items.hasError)
          const EmptyStateSliver(
            icon: CupertinoIcons.exclamationmark_triangle,
            title: 'Your wardrobe didn\'t open',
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
    return SliverSafeArea(
      top: false,
      sliver: SliverPadding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        sliver: SliverMainAxisGroup(
          slivers: [
            for (final (i, group) in groups.indexed) ...[
              if (i > 0)
                const SliverToBoxAdapter(child: WardrobeGroupDivider()),
              SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: AppSpacing.sm,
                  crossAxisSpacing: AppSpacing.sm,
                ),
                itemCount: group.length + (i == 0 ? 1 : 0),
                itemBuilder: (context, index) {
                  if (i == 0 && index == 0) {
                    return AddPieceTile(onPressed: () => openAddPiece(context));
                  }
                  final item = group[i == 0 ? index - 1 : index];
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

/// Thin line between two categories' rows.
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
