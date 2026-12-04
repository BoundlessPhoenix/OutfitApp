import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

/// Bottom action bar, pinned within thumb reach.
class OutfitActions extends StatelessWidget {
  const OutfitActions({
    super.key,
    required this.saved,
    required this.onAnotherIdea,
    required this.onToggleSaved,
  });

  final bool saved;
  final VoidCallback onAnotherIdea;
  final VoidCallback onToggleSaved;

  @override
  Widget build(BuildContext context) {
    // At large text sizes, stack the buttons so labels never break mid-word.
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >
        AppSizes.stackButtonsTextScale;
    final another = CupertinoButton.filled(
      onPressed: onAnotherIdea,
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(CupertinoIcons.arrow_2_circlepath, size: 20),
          SizedBox(width: AppSpacing.sm),
          Flexible(child: Text('Another idea')),
        ],
      ),
    );
    final save = Semantics(
      toggled: saved,
      child: CupertinoButton.tinted(
        onPressed: onToggleSaved,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              saved ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
              size: 20,
              color: saved ? AppColors.saved.resolveFrom(context) : null,
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(child: Text(saved ? 'Saved' : 'Save')),
          ],
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.pageBackground.resolveFrom(context),
        border: Border(
          top: BorderSide(
            color: AppColors.separator.resolveFrom(context),
            width: 0,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    another,
                    const SizedBox(height: AppSpacing.sm),
                    save,
                  ],
                )
              : Row(
                  children: [
                    Expanded(flex: 3, child: another),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(flex: 2, child: save),
                  ],
                ),
        ),
      ),
    );
  }
}
