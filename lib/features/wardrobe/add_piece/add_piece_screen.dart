import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_button.dart';
import 'package:outfit_app/app/widgets/cutout_image.dart';
import 'package:outfit_app/data/imaging/cutout_status.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_controller.dart';
import 'package:outfit_app/features/wardrobe/add_piece/photo_source_sheet.dart';
import 'package:outfit_app/features/wardrobe/widgets/category_picker.dart';
import 'package:outfit_app/platform/photo_source.dart';

/// New Piece: the cutout (or why there isn't one), a category, then Save.
class AddPieceScreen extends ConsumerWidget {
  const AddPieceScreen({super.key, required this.photo});

  final PickedPhoto photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = addPieceProvider(photo);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final source = ref.watch(photoSourceProvider);
    final finishing = state.isFinishing;

    Future<void> redo(PhotoOrigin origin) async {
      final next = await pickPiecePhoto(context, source, origin: origin);
      if (next != null && context.mounted) controller.retake(next);
    }

    Future<void> save() async {
      if (!await controller.save()) return;
      unawaited(HapticFeedback.lightImpact());
      if (context.mounted) context.pop();
    }

    final tip = switch (state.phase) {
      AddPiecePhase.unreadable => cutoutTip(CutoutStatus.unreadable),
      AddPiecePhase.failed => cutoutTip(state.staged!.status),
      AddPiecePhase.saveFailed => "Couldn't save this piece. Try again.",
      AddPiecePhase.saveLost =>
        "Couldn't save this piece. Take or choose the photo again.",
      _ => null,
    };
    final retry = switch (state.phase) {
      AddPiecePhase.failed ||
      AddPiecePhase.unreadable ||
      AddPiecePhase.saveLost => true,
      _ => false,
    };

    return CupertinoPageScaffold(
      backgroundColor: AppColors.pageBackground,
      navigationBar: CupertinoNavigationBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.barBackground,
        border: Border(
          bottom: BorderSide(
            color: AppColors.separator.resolveFrom(context),
            width: 0,
          ),
        ),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size.square(AppSizes.minTapTarget),
          onPressed: finishing ? null : () => context.pop(),
          child: Text(
            'Cancel',
            style: TextStyle(
              color: (finishing ? AppColors.disabledText : AppColors.accent)
                  .resolveFrom(context),
            ),
          ),
        ),
        middle: const Text('New Piece'),
      ),
      child: Column(
        children: [
          Expanded(
            child: SafeArea(
              bottom: false,
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.lg,
                      AppSpacing.lg,
                      0,
                    ),
                    sliver: SliverFillRemaining(
                      hasScrollBody: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // The fixed height is only the intrinsic size: a tall photo can't push the tiles down.
                          Expanded(
                            child: SizedBox(
                              height: AppWardrobe.previewMinHeight,
                              child: _Preview(state: state),
                            ),
                          ),
                          if (tip != null)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: AppSpacing.md,
                              ),
                              child: Text(
                                tip,
                                textAlign: TextAlign.center,
                                style: AppText.subheadline(context).copyWith(
                                  color: AppColors.secondaryText.resolveFrom(
                                    context,
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(height: AppSpacing.md),
                          _RedoButtons(
                            canTakePhoto: source.canTakePhoto,
                            emphasized: retry,
                            onRedo: finishing ? null : redo,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Semantics(
                            header: true,
                            child: Text(
                              'Category',
                              style: AppText.headline(context),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          CategoryPicker(
                            selected: state.category,
                            onSelected: finishing
                                ? null
                                : (category) {
                                    HapticFeedback.selectionClick();
                                    controller.selectCategory(category);
                                  },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                0,
              ),
              child: AppButton(
                label: 'Save',
                kind: AppButtonKind.filled,
                onPressed: state.canSave ? save : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One short line on how to reshoot; null when the cutout worked.
String? cutoutTip(CutoutStatus status) => switch (status) {
  CutoutStatus.ok => null,
  CutoutStatus.unreadable =>
    "This photo couldn't be opened. Try a JPEG or PNG.",
  CutoutStatus.tooSmall => 'This photo is too small. Try a bigger one.',
  CutoutStatus.clutteredBackground =>
    'The background is too busy. Try a plain one.',
  CutoutStatus.lowContrast =>
    "Couldn't find the edges. Try a background that contrasts with the piece.",
  CutoutStatus.noItem =>
    "Couldn't find the piece. Move closer so it fills more of the photo.",
  CutoutStatus.fillsFrame =>
    'The piece fills the whole photo. Step back a little.',
  CutoutStatus.cutOff => 'Part of the piece is cut off. Fit all of it in.',
};

/// The card on top: a spinner, then the cutout, the uncut photo, or a warning icon.
class _Preview extends ConsumerWidget {
  const _Preview({required this.state});

  final AddPieceState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = state.staged?.previewPath;
    final shown = switch (state.phase) {
      AddPiecePhase.saving ||
      AddPiecePhase.saved ||
      AddPiecePhase.saveFailed => AddPiecePhase.ready,
      final phase => phase,
    };
    final Widget child = switch (shown) {
      AddPiecePhase.processing => Semantics(
        label: 'Cutting out the piece',
        liveRegion: true,
        child: CupertinoActivityIndicator(
          radius: AppSpacing.lg,
          color: AppColors.secondaryText.resolveFrom(context),
        ),
      ),
      _ when path == null => ExcludeSemantics(
        child: Icon(
          CupertinoIcons.exclamationmark_triangle,
          size: AppSizes.emptyStateIcon,
          color: AppColors.secondaryText.resolveFrom(context),
        ),
      ),
      _ => Semantics(
        image: true,
        label: shown == AddPiecePhase.ready
            ? 'Cutout of the piece'
            : 'Your photo',
        child: shown == AddPiecePhase.ready
            ? CutoutImage(
                image: ref.watch(pieceImageProvider)(path),
                errorBuilder: _brokenImage,
              )
            : Image(
                image: ref.watch(pieceImageProvider)(path),
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: _brokenImage,
              ),
      ),
    };
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.cardBackground.resolveFrom(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: AnimatedSwitcher(
        duration: AppMotion.reduced(context)
            ? Duration.zero
            : AppWardrobe.previewSwap,
        child: KeyedSubtree(
          key: ValueKey((shown, path)),
          child: Center(child: child),
        ),
      ),
    );
  }
}

Widget _brokenImage(BuildContext context, Object error, StackTrace? stack) =>
    Icon(
      CupertinoIcons.photo,
      size: AppSizes.emptyStateIcon,
      color: AppColors.secondaryText.resolveFrom(context),
    );

/// Retake (where there's a camera) and Choose Another; side by side unless text is large.
class _RedoButtons extends StatelessWidget {
  const _RedoButtons({
    required this.canTakePhoto,
    required this.emphasized,
    required this.onRedo,
  });

  final bool canTakePhoto;

  /// After a failed cutout the first button is filled: retaking is the way on.
  final bool emphasized;
  final ValueChanged<PhotoOrigin>? onRedo;

  @override
  Widget build(BuildContext context) {
    final onRedo = this.onRedo;
    final buttons = [
      if (canTakePhoto)
        AppButton(
          label: 'Retake',
          icon: CupertinoIcons.camera,
          onPressed: onRedo == null ? null : () => onRedo(PhotoOrigin.camera),
        ),
      AppButton(
        label: 'Choose Another',
        icon: CupertinoIcons.photo,
        onPressed: onRedo == null ? null : () => onRedo(PhotoOrigin.library),
      ),
    ];
    if (emphasized) {
      final first = buttons.first;
      buttons[0] = AppButton(
        label: first.label,
        icon: first.icon,
        kind: AppButtonKind.filled,
        onPressed: first.onPressed,
      );
    }
    final stacked =
        buttons.length == 1 ||
        MediaQuery.textScalerOf(context).scale(1) >
            AppWardrobe.categoryTwoColumnScale;
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, button) in buttons.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            button,
          ],
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: buttons[0]),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: buttons[1]),
      ],
    );
  }
}
