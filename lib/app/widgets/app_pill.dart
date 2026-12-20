import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

/// A rounded label button; a non-null [selected] makes it a choice chip, accent-tinted when picked.
class AppPill extends StatelessWidget {
  const AppPill({
    super.key,
    this.icon,
    required this.label,
    this.trailing,
    this.selected,
    this.margin,
    required this.onPressed,
  });

  final IconData? icon;
  final String label;
  final IconData? trailing;
  final bool? selected;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final accent = AppColors.accent.resolveFrom(context);
    final secondary = AppColors.secondaryText.resolveFrom(context);
    final icon = this.icon;
    final trailing = this.trailing;
    final picked = selected ?? false;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size.square(AppSizes.minTapTarget),
      onPressed: onPressed,
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSizes.chipHeight),
        margin: margin,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: (picked ? AppColors.accentTint : AppColors.chipBackground)
              .resolveFrom(context),
          borderRadius: BorderRadius.circular(AppRadius.chip),
          // Same width unselected, so selecting never reflows the row; the border is the non-colour cue.
          border: selected == null
              ? null
              : Border.all(
                  color: picked ? accent : accent.withValues(alpha: 0),
                  width: AppSheet.selectedBorder,
                ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: scaler.scale(AppIconSize.inline),
                color: secondary,
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
            Flexible(
              child: Text(
                label,
                style: AppText.subheadline(context).copyWith(
                  color: picked
                      ? accent
                      : AppColors.primaryText.resolveFrom(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpacing.xs),
              Icon(
                trailing,
                size: scaler.scale(AppIconSize.chevron),
                color: secondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
