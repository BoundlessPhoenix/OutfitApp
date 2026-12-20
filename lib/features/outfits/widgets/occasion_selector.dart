import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_pill.dart';
import 'package:outfit_app/app/widgets/app_sheet.dart';
import 'package:outfit_app/features/outfits/occasions.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// Pill showing the current occasion; tapping it opens the occasion sheet.
class OccasionSelector extends StatelessWidget {
  const OccasionSelector({
    super.key,
    required this.occasion,
    required this.onPressed,
  });

  final Occasion occasion;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Occasion',
      hint: 'Opens the list of occasions',
      child: AppPill(
        icon: occasion.icon,
        label: occasion.label,
        trailing: CupertinoIcons.chevron_down,
        onPressed: onPressed,
      ),
    );
  }
}

/// Debug only: the shown idea's score; tapping it lists the rules behind it.
class ScorePill extends StatelessWidget {
  const ScorePill({super.key, required this.idea});

  final OutfitIdea idea;

  Future<void> _showWhy(BuildContext context) => showAppSheet<void>(
    context,
    builder: (context) => AppSheetFrame(
      title: 'Why This Outfit',
      message:
          'Score ${idea.score}.'
          '${idea.poor ? ' Poor pairings come after the others.' : ''}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          for (final c in idea.contributions)
            Text('${c.points > 0 ? '+' : ''}${c.points} ${c.text}'),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final label = 'Score ${idea.score}';
    return Semantics(
      button: true,
      label: '$label, why this outfit',
      excludeSemantics: true,
      onTap: () => _showWhy(context),
      child: AppPill(
        icon: CupertinoIcons.info_circle,
        label: label,
        onPressed: () => _showWhy(context),
      ),
    );
  }
}

/// Bottom sheet of occasion tiles with [selected] highlighted; returns the chosen one.
Future<Occasion?> showOccasionSheet(
  BuildContext context, {
  required Occasion selected,
}) {
  return showAppSheet<Occasion>(
    context,
    builder: (context) => AppSheetFrame(
      title: 'Occasion',
      child: AppSheetTileGrid(
        tiles: [
          for (final occasion in Occasion.values)
            AppSheetTile(
              icon: occasion.icon,
              label: occasion.label,
              selected: occasion == selected,
              onTap: () => closeAppSheet(context, occasion),
            ),
        ],
      ),
    ),
  );
}
