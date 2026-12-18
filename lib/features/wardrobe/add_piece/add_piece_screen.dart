import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_button.dart';
import 'package:outfit_app/app/widgets/cutout_image.dart';
import 'package:outfit_app/app/widgets/piece_surface.dart';
import 'package:outfit_app/data/imaging/cutout_status.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_actions.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_controller.dart';
import 'package:outfit_app/features/wardrobe/widgets/category_picker.dart';
import 'package:outfit_app/platform/photo_source.dart';

/// New Piece: a photo and its cutout (or why there isn't one), a category, then Save.
class AddPieceScreen extends ConsumerStatefulWidget {
  const AddPieceScreen({super.key});

  @override
  ConsumerState<AddPieceScreen> createState() => _AddPieceScreenState();
}

class _AddPieceScreenState extends ConsumerState<AddPieceScreen> {
  // Keys this screen's controller, so a second New Piece never shares it.
  final _session = Object();

  // A picker is open; a second tap mustn't open another.
  bool _picking = false;

  @override
  Widget build(BuildContext context) {
    final provider = addPieceProvider(_session);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final source = ref.watch(photoSourceProvider);
    final finishing = state.isFinishing;
    final hasPhoto = state.phase != AddPiecePhase.empty;

    Future<void> pick(PhotoOrigin origin) async {
      if (_picking) return;
      setState(() => _picking = true);
      try {
        final photo = await pickPiecePhoto(context, source, origin);
        if (photo != null && context.mounted) controller.usePhoto(photo);
      } finally {
        if (mounted) setState(() => _picking = false);
      }
    }

    final onPick = finishing || _picking ? null : pick;
    final hint = saveHint(state);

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
      AddPiecePhase.duplicate => duplicatePhotoTip,
      _ => null,
    };
    final retry = switch (state.phase) {
      AddPiecePhase.failed ||
      AddPiecePhase.unreadable ||
      AddPiecePhase.saveLost ||
      AddPiecePhase.duplicate => true,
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
                          Expanded(
                            child: hasPhoto
                                // The fixed height is only the intrinsic size: a tall photo can't push the tiles down.
                                ? SizedBox(
                                    height: AppWardrobe.previewMinHeight,
                                    child: _Preview(state: state),
                                  )
                                : ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minHeight: AppWardrobe.previewMinHeight,
                                    ),
                                    child: _PhotoPrompt(
                                      canTakePhoto: source.canTakePhoto,
                                      onPick: onPick,
                                    ),
                                  ),
                          ),
                          if (tip != null)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: AppSpacing.md,
                              ),
                              child: Semantics(
                                liveRegion: true,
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
                            ),
                          if (hasPhoto) ...[
                            const SizedBox(height: AppSpacing.md),
                            _PhotoButtons(
                              canTakePhoto: source.canTakePhoto,
                              takeLabel: 'Retake',
                              chooseLabel: 'Choose Another',
                              takeKind: retry
                                  ? AppButtonKind.filled
                                  : AppButtonKind.tinted,
                              onPick: onPick,
                            ),
                          ],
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppButton(
                    label: 'Save',
                    kind: AppButtonKind.filled,
                    onPressed: state.canSave ? save : null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  // An empty line when there's no hint, so Save never jumps.
                  Text(
                    hint ?? '',
                    textAlign: TextAlign.center,
                    style: AppText.footnote(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What Save still needs; null once it's on, while saving, or when a retake tip already shows.
String? saveHint(AddPieceState state) {
  final noCategory = state.category == null;
  return switch (state.phase) {
    AddPiecePhase.empty =>
      noCategory ? 'Add a photo and choose a category.' : 'Add a photo.',
    AddPiecePhase.processing ||
    AddPiecePhase.ready ||
    AddPiecePhase.saveFailed when noCategory => 'Choose a category.',
    _ => null,
  };
}

const duplicatePhotoTip =
    'This photo is already in your wardrobe. Try a different one.';

/// One short line on how to reshoot; null when the cutout worked.
String? cutoutTip(CutoutStatus status) => switch (status) {
  CutoutStatus.ok => null,
  CutoutStatus.unreadable =>
    "This photo couldn't be opened. Try a JPEG or PNG.",
  CutoutStatus.tooSmall => 'This photo is too small. Try a bigger one.',
  CutoutStatus.tooManyPieces => 'Photograph one piece at a time.',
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
      AddPiecePhase.saveFailed ||
      AddPiecePhase.duplicate => AddPiecePhase.ready,
      final phase => phase,
    };
    final image = path == null ? null : ref.watch(pieceImageProvider)(path);
    // Built under the surface, so colours resolve to its light-mode values.
    Widget content(BuildContext context) => switch (shown) {
      AddPiecePhase.processing => Semantics(
        label: 'Cutting out the piece',
        liveRegion: true,
        child: CupertinoActivityIndicator(
          radius: AppSpacing.lg,
          color: AppColors.secondaryText.resolveFrom(context),
        ),
      ),
      _ when image == null => ExcludeSemantics(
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
            ? CutoutImage(image: image, errorBuilder: _brokenImage)
            : Image(
                image: image,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: _brokenImage,
              ),
      ),
    };
    return PieceSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: AnimatedSwitcher(
        duration: AppMotion.reduced(context)
            ? Duration.zero
            : AppWardrobe.previewSwap,
        child: KeyedSubtree(
          key: ValueKey((shown, path)),
          child: Center(child: Builder(builder: content)),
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

/// Before a photo: the background tip and the buttons to take or choose one.
class _PhotoPrompt extends StatelessWidget {
  const _PhotoPrompt({required this.canTakePhoto, required this.onPick});

  final bool canTakePhoto;
  final ValueChanged<PhotoOrigin>? onPick;

  @override
  Widget build(BuildContext context) {
    final secondary = AppColors.secondaryText.resolveFrom(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.cardBackground.resolveFrom(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Icon(
              CupertinoIcons.camera_viewfinder,
              size: MediaQuery.textScalerOf(context)
                  .scale(AppWardrobe.promptIcon),
              color: secondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            backgroundTip,
            textAlign: TextAlign.center,
            style: AppText.subheadline(context).copyWith(color: secondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          _PhotoButtons(
            canTakePhoto: canTakePhoto,
            takeLabel: 'Take Photo',
            chooseLabel: 'Choose Photo',
            takeKind: AppButtonKind.accentTinted,
            onPick: onPick,
          ),
        ],
      ),
    );
  }
}

/// Take (where there's a camera) and Choose; side by side unless text is large.
class _PhotoButtons extends StatelessWidget {
  const _PhotoButtons({
    required this.canTakePhoto,
    required this.takeLabel,
    required this.chooseLabel,
    required this.takeKind,
    required this.onPick,
  });

  final bool canTakePhoto;
  final String takeLabel;
  final String chooseLabel;

  /// The first button's look; Choose alone takes it when there's no camera.
  final AppButtonKind takeKind;
  final ValueChanged<PhotoOrigin>? onPick;

  @override
  Widget build(BuildContext context) {
    final onPick = this.onPick;
    VoidCallback? from(PhotoOrigin origin) =>
        onPick == null ? null : () => onPick(origin);
    final buttons = [
      if (canTakePhoto)
        AppButton(
          label: takeLabel,
          icon: CupertinoIcons.camera,
          kind: takeKind,
          onPressed: from(PhotoOrigin.camera),
        ),
      AppButton(
        label: chooseLabel,
        icon: CupertinoIcons.photo,
        kind: canTakePhoto ? AppButtonKind.tinted : takeKind,
        onPressed: from(PhotoOrigin.library),
      ),
    ];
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
