import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

enum AppButtonKind {
  /// Accent fill: the screen's main action.
  filled,

  /// Soft grey fill: secondary actions.
  tinted,

  /// Soft teal fill with a teal label, like the Add a Piece tile.
  accentTinted,

  /// Red fill: actions that can't be undone.
  destructive,
}

/// Full-width rounded button with a title-case label; null [onPressed] disables it.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = AppButtonKind.tinted,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final (fill, ink) = !enabled
        ? (AppColors.chipBackground, AppColors.disabledText)
        : switch (kind) {
            AppButtonKind.filled => (
              AppColors.accentFill,
              AppColors.onAccentFill,
            ),
            AppButtonKind.tinted => (
              AppColors.chipBackground,
              AppColors.primaryText,
            ),
            AppButtonKind.accentTinted => (
              AppColors.accentTint,
              AppColors.accent,
            ),
            AppButtonKind.destructive => (
              AppColors.destructiveFill,
              AppColors.onDestructiveFill,
            ),
          };
    final color = ink.resolveFrom(context);
    final style = AppText.headline(context).copyWith(color: color);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(AppSizes.minTapTarget),
        onPressed: onPressed,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSheet.buttonMinHeight,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: fill.resolveFrom(context),
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: MediaQuery.textScalerOf(context)
                      .scale(AppIconSize.inline),
                  color: color,
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(
                child: Text(label, textAlign: TextAlign.center, style: style),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
