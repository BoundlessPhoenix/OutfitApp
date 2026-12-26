import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/debug_details.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_button.dart';
import 'package:outfit_app/app/widgets/app_list_section.dart';
import 'package:outfit_app/app/widgets/app_sheet.dart';
import 'package:outfit_app/app/widgets/cutout_image.dart';
import 'package:outfit_app/app/widgets/piece_art.dart';
import 'package:outfit_app/app/widgets/piece_surface.dart';
import 'package:outfit_app/app/widgets/warning_mark.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';
import 'package:outfit_app/features/wardrobe/widgets/piece_debug_section.dart';
import 'package:outfit_app/features/wardrobe/widgets/type_picker.dart';

/// One piece: its cutout, its type, and Delete Piece.
class PieceDetailScreen extends ConsumerStatefulWidget {
  const PieceDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<PieceDetailScreen> createState() => _PieceDetailScreenState();
}

class _PieceDetailScreenState extends ConsumerState<PieceDetailScreen> {
  // Still drawn while the page slides away after a delete.
  ClothingItem? _last;

  @override
  Widget build(BuildContext context) {
    final item =
        ref.watch(
          wardrobeItemsProvider.select(
            (items) => items.value?.where((i) => i.id == widget.id).firstOrNull,
          ),
        ) ??
        _last;
    _last = item;
    return CupertinoPageScaffold(
      backgroundColor: AppColors.pageBackground,
      navigationBar: CupertinoNavigationBar(
        previousPageTitle: 'Wardrobe',
        border: AppTheme.barBorder(context),
        middle: item == null ? null : Text(item.category.label),
      ),
      child: item == null
          ? const SizedBox.shrink()
          : SafeArea(child: _Details(item: item)),
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.item});

  // Lines the rows up with the photo card.
  static const _rowMargin = EdgeInsets.fromLTRB(
    AppSpacing.lg,
    AppSpacing.xl,
    AppSpacing.lg,
    0,
  );

  final ClothingItem item;

  Future<void> _changeType(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(wardrobeRepositoryProvider);
    final picked = await showTypeSheet(
      context,
      category: item.category,
      selected: item.type,
    );
    if (picked == null || picked == item.type) return;
    try {
      await repository.updateType(item.id, picked);
    } catch (_) {
      if (!context.mounted) return;
      await showAppSheet<void>(
        context,
        builder: (context) => AppSheetFrame(
          title: "Couldn't Change Type",
          message: 'Try again in a moment.',
          child: AppButton(
            label: 'OK',
            onPressed: () => closeAppSheet<void>(context),
          ),
        ),
      );
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(wardrobeRepositoryProvider);
    final wornIn = (await repository.savedOutfitsWearing(item.id)).length;
    if (!context.mounted) return;
    final confirmed = await showConfirmSheet(
      context,
      title: 'Delete This Piece?',
      message: switch (wornIn) {
        0 => null,
        1 => 'This will remove 1 saved outfit.',
        final n => 'This will remove $n saved outfits.',
      },
      action: 'Delete',
    );
    if (!confirmed || !context.mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    // Leave first, so the page slides away showing the piece, not a blank screen.
    context.pop();
    try {
      await repository.deleteItem(item.id);
    } catch (_) {
      // The page is gone; a piece that survives just stays in the grid.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final secondary = AppColors.secondaryText.resolveFrom(context);
    final scaler = MediaQuery.textScalerOf(context);
    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: PieceSurface(
            height:
                MediaQuery.sizeOf(context).height *
                AppWardrobe.detailImageFraction,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Semantics(
              image: true,
              label: item.displayLabel,
              child: CutoutImage(
                image: ref.watch(pieceImageProvider)(item.imagePath),
                errorBuilder: (context, error, stack) => PieceArt(
                  shape: item.category.shape,
                  color: AppColors.secondaryText.resolveFrom(context),
                  width: double.infinity,
                  height: double.infinity,
                  tile: false,
                ),
              ),
            ),
          ),
        ),
        AppListSection(
          margin: _rowMargin,
          children: [
            CupertinoListTile(
              backgroundColorActivated: AppColors.chipBackground,
              title: const Text('Type'),
              additionalInfo: switch (item.type) {
                final type? => AppListValue(type.label),
                null => Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.xs,
                  children: [
                    WarningMark(size: scaler.scale(AppIconSize.inline)),
                    const AppListValue('Not Set'),
                  ],
                ),
              },
              trailing: Icon(
                CupertinoIcons.chevron_forward,
                size: scaler.scale(AppIconSize.chevron),
                color: secondary,
              ),
              onTap: () => _changeType(context, ref),
            ),
          ],
        ),
        if (ref.watch(debugDetailsProvider))
          PieceDebugSection(item: item, margin: _rowMargin),
        AppListSection(
          margin: _rowMargin,
          children: [
            AppDestructiveRow(
              label: 'Delete Piece',
              onTap: () => _delete(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}
