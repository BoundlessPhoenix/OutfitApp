import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_list_section.dart';
import 'package:outfit_app/app/widgets/app_sheet.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/features/outfits/widgets/outfit_card.dart';
import 'package:outfit_app/features/saved/saved_outfits.dart';

/// One saved outfit head to toe, with Unsave Outfit below it.
class SavedOutfitScreen extends ConsumerStatefulWidget {
  const SavedOutfitScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<SavedOutfitScreen> createState() => _SavedOutfitScreenState();
}

class _SavedOutfitScreenState extends ConsumerState<SavedOutfitScreen> {
  // Still drawn while the page slides away after an unsave.
  SavedOutfit? _last;
  var _labels = false;

  void _toggleLabels() => setState(() => _labels = !_labels);

  Future<void> _unsave() async {
    final repository = ref.read(savedOutfitsRepositoryProvider);
    final route = ModalRoute.of(context);
    final confirmed = await showConfirmSheet(
      context,
      title: 'Unsave This Outfit?',
      message: 'Your clothes stay in your wardrobe.',
      action: 'Unsave',
    );
    if (!confirmed || !mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    context.pop();
    // Once the page is gone, so the card is seen leaving the list.
    await route?.completed;
    try {
      await repository.unsave(widget.id);
    } catch (_) {
      // The card just stays in the list.
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved =
        ref.watch(
          savedOutfitsProvider.select(
            (all) => all.value?.where((o) => o.id == widget.id).firstOrNull,
          ),
        ) ??
        _last;
    _last = saved;
    return CupertinoPageScaffold(
      backgroundColor: AppColors.pageBackground,
      navigationBar: CupertinoNavigationBar(
        previousPageTitle: 'Saved',
        backgroundColor: AppColors.barBackground,
        border: Border(
          bottom: BorderSide(
            color: AppColors.separator.resolveFrom(context),
            width: 0,
          ),
        ),
        middle: const Text('Outfit'),
      ),
      child: saved == null
          ? const SizedBox.shrink()
          : SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, area) => SingleChildScrollView(
                        primary: false,
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.lg,
                          AppSpacing.lg,
                          0,
                        ),
                        // Fills the space above Unsave; below the art floor it scrolls instead.
                        child: _card(
                          saved,
                          Size(
                            area.maxWidth - AppSpacing.lg * 2,
                            math.max(
                              OutfitCard.minHeight,
                              (area.maxHeight - AppSpacing.lg).floorToDouble(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  AppListSection(
                    margin: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.xl,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    children: [
                      CupertinoListTile(
                        backgroundColorActivated: AppColors.chipBackground,
                        title: Text(
                          'Unsave Outfit',
                          style: TextStyle(
                            color: AppColors.destructive.resolveFrom(context),
                          ),
                        ),
                        onTap: _unsave,
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Widget _card(SavedOutfit saved, Size size) => Semantics(
    container: true,
    label: 'Outfit',
    onTap: _toggleLabels,
    onTapHint: _labels ? 'Hide labels' : 'Show labels',
    child: GestureDetector(
      excludeFromSemantics: true,
      onTap: _toggleLabels,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: _labels ? 1 : 0),
        duration: AppMotion.reduced(context)
            ? Duration.zero
            : AppOutfitCard.labelToggle,
        curve: Curves.easeInOut,
        builder: (context, labels, _) =>
            OutfitCard(outfit: saved.outfit, size: size, labels: labels),
      ),
    ),
  );
}
