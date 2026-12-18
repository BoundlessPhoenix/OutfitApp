import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/empty_state.dart';
import 'package:outfit_app/app/widgets/piece_surface.dart';
import 'package:outfit_app/app/widgets/tab_page.dart';
import 'package:outfit_app/features/outfits/widgets/piece_image.dart';
import 'package:outfit_app/features/saved/saved_outfits.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';

/// Saved outfits as rows of pictures, newest first; tap one to see it head to toe.
class SavedScreen extends ConsumerWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedOutfitsProvider);
    final list = saved.value;
    return TabPage(
      title: 'Saved',
      slivers: [
        if (list != null)
          _SavedList(outfits: list)
        else if (saved.hasError)
          const EmptyStateSliver(
            icon: CupertinoIcons.exclamationmark_triangle,
            title: "Your Saved Outfits Didn't Open",
            message: 'Close the app and open it again.',
          ),
      ],
    );
  }
}

/// The cards; ones that drop out of the list fold away before it closes up.
class _SavedList extends StatefulWidget {
  const _SavedList({required this.outfits});

  final List<SavedOutfit> outfits;

  @override
  State<_SavedList> createState() => _SavedListState();
}

class _SavedListState extends State<_SavedList>
    with SingleTickerProviderStateMixin {
  late final _fold = AnimationController(vsync: this, duration: AppSaved.leave);
  late final _left = _fold.drive(
    Tween(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeOut)),
  );
  late var _shown = widget.outfits;
  var _leaving = <String>{};

  @override
  void didUpdateWidget(_SavedList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.outfits;
    final after = widget.outfits;
    if (identical(before, after)) return;
    final byId = {for (final o in after) o.id: o};
    final gone = {
      for (final o in before)
        if (!byId.containsKey(o.id)) o.id,
    };
    final onlyRemoved = listEquals(
      [
        for (final o in before)
          if (!gone.contains(o.id)) o.id,
      ],
      [for (final o in after) o.id],
    );
    // A save happens off screen, so only removals (an unsave, a deleted piece) animate.
    if (gone.isEmpty || !onlyRemoved || AppMotion.reduced(context)) {
      _shown = after;
      _leaving = {};
      return;
    }
    _shown = [for (final o in before) byId[o.id] ?? o];
    _leaving = gone;
    _fold.forward(from: 0).then((_) {
      if (!mounted) return;
      setState(() {
        _shown = widget.outfits;
        _leaving = {};
      });
    });
  }

  @override
  void dispose() {
    _fold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_shown.isEmpty) {
      return const EmptyStateSliver(
        icon: CupertinoIcons.heart,
        title: 'No Saved Outfits Yet',
        message:
            'On the Outfits tab, swipe right on one you like to keep it here.',
      );
    }
    return SliverSafeArea(
      top: false,
      sliver: SliverPadding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        sliver: SliverList.builder(
          itemCount: _shown.length,
          itemBuilder: (context, i) {
            final saved = _shown[i];
            final card = Padding(
              // Below each card, so a folding card takes its gap with it.
              padding: EdgeInsets.only(
                bottom: i == _shown.length - 1 ? 0 : AppSpacing.md,
              ),
              child: _SavedCard(saved: saved),
            );
            if (!_leaving.contains(saved.id)) return card;
            return IgnorePointer(
              child: SizeTransition(
                sizeFactor: _left,
                child: FadeTransition(opacity: _left, child: card),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// One outfit's pieces in a row, head to toe, as one button.
class _SavedCard extends StatelessWidget {
  const _SavedCard({required this.saved});

  final SavedOutfit saved;

  @override
  Widget build(BuildContext context) {
    final pieces = saved.outfit.pieces;
    void open() => context.push(AppRoutes.savedOutfit(saved.id));
    return Semantics(
      button: true,
      label: 'Outfit: ${pieces.map((p) => p.category.label).join(', ')}',
      excludeSemantics: true,
      onTap: open,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: open,
        child: PieceSurface(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Same slots on every card, so a piece is the same size in every row.
              final slots = math.max(AppSaved.rowSlots, pieces.length);
              final slot = Size(
                (constraints.maxWidth - AppSpacing.sm * (slots - 1)) / slots,
                AppSaved.rowArtHeight,
              );
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: AppSpacing.sm,
                children: [
                  for (final piece in pieces)
                    PieceImage(item: piece, size: slot, thumbnail: true),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
