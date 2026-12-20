import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

/// Centred icon, title, optional message, detail and action; fills the remaining space.
class EmptyStateSliver extends StatelessWidget {
  const EmptyStateSliver({
    super.key,
    this.icon,
    this.iconColor = AppColors.secondaryText,
    required this.title,
    this.message,
    this.detail,
    this.action,
  });

  final IconData? icon;
  final CupertinoDynamicColor iconColor;
  final String title;
  final String? message;
  final Widget? detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                ExcludeSemantics(
                  child: Icon(
                    icon,
                    size: AppSizes.emptyStateIcon,
                    color: iconColor.resolveFrom(context),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppText.title3(context),
              ),
              if (message != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: AppText.subheadline(context).copyWith(
                    color: AppColors.secondaryText.resolveFrom(context),
                  ),
                ),
              ],
              if (detail != null) ...[
                SizedBox(
                  height: message == null ? AppSpacing.md : AppSpacing.xl,
                ),
                detail!,
              ],
              if (action != null) ...[
                const SizedBox(height: AppSpacing.xl),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
