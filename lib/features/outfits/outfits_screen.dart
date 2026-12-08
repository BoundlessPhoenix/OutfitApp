import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/features/outfits/sample_outfits.dart';
import 'package:outfit_app/features/outfits/widgets/occasion_selector.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/outfits/widgets/swipe_wash.dart';

/// Home tab: placeholder recommender cycling through hard-coded sample outfits.
class OutfitsScreen extends StatefulWidget {
  const OutfitsScreen({super.key});

  @override
  State<OutfitsScreen> createState() => _OutfitsScreenState();
}

class _OutfitsScreenState extends State<OutfitsScreen> {
  int _occasion = 0;
  final Map<int, int> _ideaByOccasion = {};
  final _swipeProgress = ValueNotifier<double>(0);

  int get _idea => _ideaByOccasion[_occasion] ?? 0;

  @override
  void initState() {
    super.initState();
    assert(
      sampleOccasions.every((o) => o.outfits.isNotEmpty),
      'Each sample occasion needs at least one outfit.',
    );
  }

  @override
  void dispose() {
    _swipeProgress.dispose();
    super.dispose();
  }

  Future<void> _chooseOccasion() async {
    final picked = await showOccasionSheet(
      context,
      occasions: sampleOccasions,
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
      // Clear, so the swipe wash reaches the top; nothing scrolls under it here.
      navigationBar: CupertinoNavigationBar.large(
        largeTitle: const Text('Outfits'),
        backgroundColor: AppColors.pageBackground
            .resolveFrom(context)
            .withValues(alpha: 0),
        border: null,
        automaticBackgroundVisibility: false,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          SwipeWash(progress: _swipeProgress),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    // As tall as the tallest occasion's pill, so the card never resizes.
                    child: IndexedStack(
                      index: _occasion,
                      alignment: AlignmentDirectional.centerStart,
                      children: [
                        for (final o in sampleOccasions)
                          OccasionSelector(
                            occasion: o,
                            onPressed: _chooseOccasion,
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: OutfitDeck(
                    outfit: outfits[_idea],
                    onSwiped: _onSwiped,
                    swipeProgress: _swipeProgress,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
