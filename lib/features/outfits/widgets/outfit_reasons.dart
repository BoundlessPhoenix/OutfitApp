import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

/// "Why this works": the reasons behind a pick.
class OutfitReasons extends StatelessWidget {
  const OutfitReasons({super.key, required this.reasons});

  final List<String> reasons;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Why this works', style: AppText.title3(context)),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final reason in reasons)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Icon(
                    CupertinoIcons.checkmark_circle_fill,
                    size: 18,
                    color: CupertinoColors.systemGreen.resolveFrom(context),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(reason, style: AppText.subheadline(context)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
