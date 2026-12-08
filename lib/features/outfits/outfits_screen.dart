import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/empty_state.dart';
import 'package:outfit_app/features/outfits/occasions.dart';
import 'package:outfit_app/features/outfits/outfit_deck_controller.dart';
import 'package:outfit_app/features/outfits/widgets/occasion_selector.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_deck.dart';
import 'package:outfit_app/features/outfits/widgets/swipe_wash.dart';
import 'package:outfit_app/features/wardrobe/add_piece/photo_source_sheet.dart';

/// Home tab: outfits picked at random from the wardrobe, one swipe at a time.
class OutfitsScreen extends ConsumerStatefulWidget {
  const OutfitsScreen({super.key});

  @override
  ConsumerState<OutfitsScreen> createState() => _OutfitsScreenState();
}

class _OutfitsScreenState extends ConsumerState<OutfitsScreen> {
  int _occasion = 0;
  final _swipeProgress = ValueNotifier<double>(0);

  @override
  void dispose() {
    _swipeProgress.dispose();
    super.dispose();
  }

  Future<void> _chooseOccasion() async {
    final picked = await showOccasionSheet(
      context,
      occasions: occasions,
      selectedIndex: _occasion,
    );
    if (picked == null || picked == _occasion || !mounted) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() => _occasion = picked);
  }

  // Saved is still a placeholder, so both choices just move on.
  void _onSwiped(SwipeChoice choice) =>
      unawaited(ref.read(outfitDeckProvider.notifier).advance());

  @override
  Widget build(BuildContext context) {
    final deck = ref.watch(outfitDeckProvider);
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
                        EmptyStateSliver(
                          icon: CupertinoIcons.square_stack_3d_up,
                          title: 'Nothing to pair yet',
                          message: 'Add a top and bottoms, or a dress, and outfit ideas will appear here.',
                          action: CupertinoButton.filled(
                            onPressed: () => startAddPiece(context, ref),
                            child: const Text('Add a Piece'),
                          ),
                        )
                      else if (deck.hasError)
                        const EmptyStateSliver(
                          icon: CupertinoIcons.exclamationmark_triangle,
                          title: 'Your wardrobe didn\'t open',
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
                        child: Align(
                          alignment: Alignment.centerLeft,
                          // As tall as the tallest occasion's pill, so the card never resizes.
                          child: IndexedStack(
                            index: _occasion,
                            alignment: AlignmentDirectional.centerStart,
                            children: [
                              for (final o in occasions)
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
