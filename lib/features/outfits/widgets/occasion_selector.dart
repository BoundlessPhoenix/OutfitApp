import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_sheet.dart';
import 'package:outfit_app/features/outfits/outfit_preview_models.dart';

/// Pill showing the current occasion; tapping it opens the occasion sheet.
class OccasionSelector extends StatelessWidget {
  const OccasionSelector({
    super.key,
    required this.occasion,
    required this.onPressed,
  });

  final SampleOccasion occasion;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final secondary = AppColors.secondaryText.resolveFrom(context);
    return Semantics(
      container: true,
      label: 'Occasion',
      hint: 'Opens the list of occasions',
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(AppSizes.minTapTarget),
        onPressed: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSizes.chipHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.chipBackground.resolveFrom(context),
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                occasion.icon,
                size: scaler.scale(AppIconSize.inline),
                color: secondary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  occasion.label,
                  style: AppText.subheadline(context).copyWith(
                    color: AppColors.primaryText.resolveFrom(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                CupertinoIcons.chevron_down,
                size: scaler.scale(AppIconSize.chevron),
                color: secondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet of occasion tiles with the current one highlighted; returns the chosen index.
Future<int?> showOccasionSheet(
  BuildContext context, {
  required List<SampleOccasion> occasions,
  required int selectedIndex,
}) {
  return showAppSheet<int>(
    context,
    builder: (context) => AppSheetFrame(
      title: 'Occasion',
      child: AppSheetTileGrid(
        tiles: [
          for (final (i, occasion) in occasions.indexed)
            AppSheetTile(
              icon: occasion.icon,
              label: occasion.label,
              selected: i == selectedIndex,
              onTap: () => closeAppSheet(context, i),
            ),
        ],
      ),
    ),
  );
}
