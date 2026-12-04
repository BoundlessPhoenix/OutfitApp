import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/features/outfits/sample_outfits.dart';
import 'package:outfit_app/features/outfits/widgets/occasion_chips.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_actions.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_reasons.dart';

/// Home tab: placeholder recommender cycling through hard-coded sample outfits.
class OutfitsScreen extends StatefulWidget {
  const OutfitsScreen({super.key});

  @override
  State<OutfitsScreen> createState() => _OutfitsScreenState();
}

class _OutfitsScreenState extends State<OutfitsScreen> {
  int _occasion = 0;
  final Map<int, int> _ideaByOccasion = {};
  final Set<(int, int)> _saved = {};

  int get _idea => _ideaByOccasion[_occasion] ?? 0;

  @override
  void initState() {
    super.initState();
    assert(
      sampleOccasions.every((o) => o.outfits.isNotEmpty),
      'Each sample occasion needs at least one outfit.',
    );
  }

  void _selectOccasion(int index) {
    if (index == _occasion) return;
    HapticFeedback.selectionClick();
    setState(() => _occasion = index);
  }

  void _anotherIdea() {
    HapticFeedback.selectionClick();
    final count = sampleOccasions[_occasion].outfits.length;
    setState(() => _ideaByOccasion[_occasion] = (_idea + 1) % count);
  }

  void _toggleSaved() {
    HapticFeedback.lightImpact();
    final key = (_occasion, _idea);
    setState(() => _saved.contains(key) ? _saved.remove(key) : _saved.add(key));
  }

  @override
  Widget build(BuildContext context) {
    final outfit = sampleOccasions[_occasion].outfits[_idea];
    return CupertinoPageScaffold(
      backgroundColor: AppColors.pageBackground,
      child: Column(
        children: [
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: CustomScrollView(
                slivers: [
                  const CupertinoSliverNavigationBar(
                    largeTitle: Text('Outfits'),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.sm),
                      child: OccasionChips(
                        labels: [for (final o in sampleOccasions) o.label],
                        selectedIndex: _occasion,
                        onSelected: _selectOccasion,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.xl,
                    ),
                    sliver: SliverList.list(
                      children: [
                        OutfitCard(outfit: outfit),
                        const SizedBox(height: AppSpacing.xl),
                        OutfitReasons(reasons: outfit.reasons),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          OutfitActions(
            saved: _saved.contains((_occasion, _idea)),
            onAnotherIdea: _anotherIdea,
            onToggleSaved: _toggleSaved,
          ),
        ],
      ),
    );
  }
}
