import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/debug_details.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/empty_state.dart';
import 'package:outfit_app/features/outfits/occasions.dart';
import 'package:outfit_app/features/outfits/outfit_deck_controller.dart';
import 'package:outfit_app/features/outfits/widgets/occasion_selector.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_needs.dart';
import 'package:outfit_app/features/outfits/widgets/swipe_wash.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// Home tab: the wardrobe's best outfits for the chosen occasion, one swipe at a time.
class OutfitsScreen extends ConsumerStatefulWidget {
  const OutfitsScreen({super.key});

  @override
  ConsumerState<OutfitsScreen> createState() => _OutfitsScreenState();
}

class _OutfitsScreenState extends ConsumerState<OutfitsScreen> {
  final _swipeProgress = ValueNotifier<double>(0);

  @override
  void dispose() {
    _swipeProgress.dispose();
    super.dispose();
  }

  Future<void> _chooseOccasion() async {
    final occasion = ref.read(selectedOccasionProvider);
    final picked = await showOccasionSheet(context, selected: occasion);
    if (picked == null || picked == occasion || !mounted) return;
    unawaited(HapticFeedback.selectionClick());
    ref.read(selectedOccasionProvider.notifier).choose(picked);
  }

  void _onSwiped(SwipeChoice choice) {
    final deck = ref.read(outfitDeckProvider.notifier);
    switch (choice) {
      case SwipeChoice.save:
        unawaited(deck.save());
      case SwipeChoice.skip:
        deck.advance();
    }
  }

  @override
  Widget build(BuildContext context) {
    final deck = ref.watch(outfitDeckProvider);
    final occasion = ref.watch(selectedOccasionProvider);
    final debug = ref.watch(debugDetailsProvider);
    final state = deck.value;
    final current = state?.current;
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
            child: current == null
                ? CustomScrollView(
                    primary: false,
                    slivers: [
                      if (state != null)
                        const OutfitNeedsSliver()
                      else if (deck.hasError)
                        const EmptyStateSliver(
                          icon: CupertinoIcons.exclamationmark_triangle,
                          title: "Your Wardrobe Didn't Open",
                          message: 'Close the app and open it again.',
                        ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) => Row(
                            children: [
                              // As tall as the tallest occasion's pill, so the card never resizes.
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth,
                                ),
                                child: IndexedStack(
                                  index: occasion.index,
                                  alignment: AlignmentDirectional.centerStart,
                                  children: [
                                    for (final o in Occasion.values)
                                      OccasionSelector(
                                        occasion: o,
                                        onPressed: _chooseOccasion,
                                      ),
                                  ],
                                ),
                              ),
                              if (debug)
                                Expanded(
                                  child: Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    // Shrinks into the room left rather than resizing the row.
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: ScorePill(idea: current.idea!),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: OutfitDeck(
                          outfit: current,
                          next: state?.next,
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
