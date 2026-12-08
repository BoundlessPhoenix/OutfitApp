import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/empty_state.dart';
import 'package:outfit_app/app/widgets/tab_page.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/wardrobe/add_piece/photo_source_sheet.dart';
import 'package:outfit_app/features/wardrobe/widgets/piece_tile.dart';

/// Every piece as a grid of cutouts, with Add a Piece first.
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
            action: CupertinoButton.filled(
              onPressed: () => startAddPiece(context, ref),
              child: const Text('Add a Piece'),
            ),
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

class _Grid extends ConsumerWidget {
  const _Grid({required this.items});

  final List<ClothingItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final columns =
        MediaQuery.textScalerOf(context).scale(1) > AppWardrobe.largeTextScale
        ? AppWardrobe.largeTextGridColumns
        : AppWardrobe.gridColumns;
    return SliverSafeArea(
      top: false,
      sliver: SliverPadding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        sliver: SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
          ),
          itemCount: items.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return AddPieceTile(onPressed: () => startAddPiece(context, ref));
            }
            final item = items[index - 1];
            return PieceTile(
              key: ValueKey(item.id),
              item: item,
              onPressed: () => context.push(AppRoutes.piece(item.id)),
            );
          },
        ),
      ),
    );
  }
}
