import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/features/outfits/sample_outfits.dart';
import 'package:outfit_app/features/outfits/widgets/occasion_selector.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';

/// Gesture tip under the card; set to '' to hide it.
const swipeHint = 'Swipe right to save · left for another';

/// Home tab: placeholder recommender cycling through hard-coded sample outfits.
class OutfitsScreen extends StatefulWidget {
  const OutfitsScreen({super.key});

  @override
  State<OutfitsScreen> createState() => _OutfitsScreenState();
}

class _OutfitsScreenState extends State<OutfitsScreen> {
  int _occasion = 0;
  final Map<int, int> _ideaByOccasion = {};

  int get _idea => _ideaByOccasion[_occasion] ?? 0;

  @override
  void initState() {
    super.initState();
    assert(
      sampleOccasions.every((o) => o.outfits.isNotEmpty),
      'Each sample occasion needs at least one outfit.',
    );
  }

  Future<void> _chooseOccasion() async {
    final picked = await showOccasionSheet(
      context,
      labels: [for (final o in sampleOccasions) o.label],
      selectedIndex: _occasion,
    );
    if (picked == null || picked == _occasion || !mounted) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() => _occasion = picked);
  }

  // Placeholder: nothing is stored yet, so both choices show the next idea.
  void _onSwiped(SwipeChoice choice) {
    final count = sampleOccasions[_occasion].outfits.length;
    setState(() => _ideaByOccasion[_occasion] = (_idea + 1) % count);
  }

  @override
  Widget build(BuildContext context) {
    final occasion = sampleOccasions[_occasion];
    final outfits = occasion.outfits;
    return CupertinoPageScaffold(
      backgroundColor: AppColors.pageBackground,
      navigationBar: const CupertinoNavigationBar.large(
        largeTitle: Text('Outfits'),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OccasionSelector(
                  label: occasion.label,
                  onPressed: _chooseOccasion,
                ),
              ),
            ),
            Expanded(
              child: OutfitDeck(
                outfit: outfits[_idea],
                nextOutfit: outfits[(_idea + 1) % outfits.length],
                onSwiped: _onSwiped,
              ),
            ),
            if (swipeHint.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Text(
                  swipeHint,
                  textAlign: TextAlign.center,
                  style: AppText.footnote(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
