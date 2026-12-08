import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_button.dart';
import 'package:outfit_app/app/widgets/app_list_section.dart';
import 'package:outfit_app/app/widgets/app_sheet.dart';
import 'package:outfit_app/app/widgets/cutout_image.dart';
import 'package:outfit_app/app/widgets/piece_art.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';
import 'package:outfit_app/features/wardrobe/widgets/category_picker.dart';

/// One piece: its cutout, its category, and Delete Piece.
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
        backgroundColor: AppColors.barBackground,
        border: Border(
          bottom: BorderSide(
            color: AppColors.separator.resolveFrom(context),
            width: 0,
          ),
        ),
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

  Future<void> _changeCategory(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(wardrobeRepositoryProvider);
    final picked = await showCategorySheet(context, selected: item.category);
    if (picked == null || picked == item.category) return;
    unawaited(HapticFeedback.selectionClick());
    try {
      await repository.updateItem(item.id, category: picked);
    } catch (_) {
      if (!context.mounted) return;
      await showAppSheet<void>(
        context,
        builder: (context) => AppSheetFrame(
          title: "Couldn't Change Category",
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
    final confirmed = await showAppSheet<bool>(
      context,
      builder: (context) => AppSheetFrame(
        title: 'Delete This Piece?',
        message: "It's removed from this phone.",
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppButton(
              label: 'Delete',
              kind: AppButtonKind.destructive,
              onPressed: () => closeAppSheet(context, true),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Cancel',
              onPressed: () => closeAppSheet(context, false),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    // Leave first, so the page slides away showing the piece, not a blank screen.
    if (context.mounted) context.pop();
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
          child: Container(
            height:
                MediaQuery.sizeOf(context).height *
                AppWardrobe.detailImageFraction,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.cardBackground.resolveFrom(context),
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Semantics(
              image: true,
              label: item.category.label,
              child: CutoutImage(
                image: ref.watch(pieceImageProvider)(item.imagePath),
                errorBuilder: (context, error, stack) => PieceArt(
                  shape: item.category.shape,
                  color: secondary,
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
              title: const Text('Category'),
              additionalInfo: AppListValue(item.category.label),
              trailing: Icon(
                CupertinoIcons.chevron_forward,
                size: scaler.scale(AppIconSize.chevron),
                color: secondary,
              ),
              onTap: () => _changeCategory(context, ref),
            ),
          ],
        ),
        AppListSection(
          margin: _rowMargin,
          children: [
            CupertinoListTile(
              backgroundColorActivated: AppColors.chipBackground,
              title: Text(
                'Delete Piece',
                style: TextStyle(
                  color: AppColors.destructive.resolveFrom(context),
                ),
              ),
              onTap: () => _delete(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}
