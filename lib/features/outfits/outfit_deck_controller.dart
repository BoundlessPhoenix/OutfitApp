import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/outfits/outfit_view.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// Where the deck is in the saved sequence; [current] is null when no outfit is possible.
@immutable
final class OutfitDeckState {
  /// The ideas [items] give for [seed], from [index] on.
  factory OutfitDeckState({
    required List<ClothingItem> items,
    required int seed,
    required int index,
  }) => OutfitDeckState._at(
    SeededOutfitGenerator([
      for (final item in items)
        WardrobePiece(id: item.id, category: item.category),
    ], seed: seed),
    {for (final item in items) item.id: item},
    seed,
    index,
  );

  OutfitDeckState._at(this._generator, this._byId, this.seed, this.index)
    : current = _view(_generator.ideaAt(index), _byId),
      next = _view(_generator.ideaAt(index + 1), _byId);

  final OutfitGenerator _generator;
  final Map<String, ClothingItem> _byId;
  final int seed;
  final int index;
  final OutfitView? current;
  final OutfitView? next;

  /// The same wardrobe one idea further on.
  OutfitDeckState advanced() =>
      OutfitDeckState._at(_generator, _byId, seed, index + 1);

  static OutfitView? _view(OutfitIdea? idea, Map<String, ClothingItem> byId) =>
      idea == null
      ? null
      : OutfitView([for (final piece in idea.pieces) byId[piece.id]!]);
}

final outfitDeckProvider =
    AsyncNotifierProvider<OutfitDeckController, OutfitDeckState>(
      OutfitDeckController.new,
    );

/// Random outfits from the wardrobe; the seed and position survive restarts.
class OutfitDeckController extends AsyncNotifier<OutfitDeckState> {
  @override
  Future<OutfitDeckState> build() async {
    // The notifier's own `ref` always points at the newest build, so keep this one.
    final buildRef = ref;
    final settings = ref.watch(settingsRepositoryProvider);
    final items = await ref.watch(wardrobeItemsProvider.future);
    // Within a session the shown position wins over the saved one, which may lag.
    final seed = state.value?.seed ?? await settings.getOrCreateOutfitSeed();
    final index = state.value?.index ?? await settings.outfitIndex();
    if (!buildRef.mounted) throw const _SupersededBuild();
    return OutfitDeckState(items: items, seed: seed, index: index);
  }

  /// Moves to the next idea and saves the new position.
  Future<void> advance() async {
    final shown = state.value;
    if (shown == null || shown.current == null) return;
    final moved = shown.advanced();
    state = AsyncData(moved);
    try {
      await ref.read(settingsRepositoryProvider).setOutfitIndex(moved.index);
    } on Exception catch (error) {
      // The shown position is still right; the next swipe saves again.
      debugPrint('Outfit position not saved: $error');
    }
  }

  /// Saves the shown outfit and moves to the next idea.
  Future<void> save() async {
    final ids = state.value?.current?.ids;
    if (ids == null) return;
    // First, since the deck shows the next card as soon as the swipe ends.
    final advanced = advance();
    try {
      await ref.read(savedOutfitsRepositoryProvider).save(ids);
    } on Exception catch (error) {
      debugPrint('Outfit not saved: $error');
    }
    await advanced;
  }
}

/// Ends a build a newer one replaced; Riverpod discards its result.
final class _SupersededBuild implements Exception {
  const _SupersededBuild();
}
