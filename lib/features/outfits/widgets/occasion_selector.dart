import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

/// Pill showing the current occasion; tapping it opens the occasion list.
class OccasionSelector extends StatelessWidget {
  const OccasionSelector({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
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
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.chipBackground.resolveFrom(context),
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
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
                color: AppColors.secondaryText.resolveFrom(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Action sheet of occasions with the current one ticked; returns the chosen index.
Future<int?> showOccasionSheet(
  BuildContext context, {
  required List<String> labels,
  required int selectedIndex,
}) {
  return showCupertinoModalPopup<int>(
    context: context,
    builder: (context) {
      final tickSize = MediaQuery.textScalerOf(context).scale(AppIconSize.tick);
      final tickColor = CupertinoTheme.of(context).primaryColor;
      return CupertinoActionSheet(
        title: const Text('Choose an occasion'),
        actions: [
          for (var i = 0; i < labels.length; i++)
            CupertinoActionSheetAction(
              isDefaultAction: i == selectedIndex,
              onPressed: () => Navigator.pop(context, i),
              child: Semantics(
                selected: i == selectedIndex,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Equal space either side keeps the label centred beside the tick.
                    SizedBox(width: tickSize + AppSpacing.sm),
                    Flexible(
                      child: Text(labels[i], textAlign: TextAlign.center),
                    ),
                    SizedBox(
                      width: tickSize + AppSpacing.sm,
                      child: i == selectedIndex
                          ? Align(
                              alignment: Alignment.centerRight,
                              child: Icon(
                                CupertinoIcons.checkmark_alt,
                                size: tickSize,
                                color: tickColor,
                                semanticLabel: 'Current',
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      );
    },
  );
}
