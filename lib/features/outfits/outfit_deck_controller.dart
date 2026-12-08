import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/outfits/outfit_view.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// Where the deck is in the saved sequence; [current] is null when no outfit is possible.
@immutable
final class OutfitDeckState {
  const OutfitDeckState({
    required this.index,
    required this.current,
    required this.next,
  });

  final int index;
  final OutfitView? current;
  final OutfitView? next;
}

final outfitDeckProvider =
    AsyncNotifierProvider<OutfitDeckController, OutfitDeckState>(
      OutfitDeckController.new,
    );

/// Random outfits from the wardrobe; the seed and position survive restarts.
class OutfitDeckController extends AsyncNotifier<OutfitDeckState> {
  int? _seed;
  int? _index;
  OutfitGenerator? _generator;
  Map<String, ClothingItem> _byId = const {};

  @override
  Future<OutfitDeckState> build() async {
    final settings = ref.watch(settingsRepositoryProvider);
    final items = await ref.watch(wardrobeItemsProvider.future);
    final seed = _seed ??= await settings.getOrCreateOutfitSeed();
    final index = _index ??= await settings.outfitIndex();
    final generator = SeededOutfitGenerator([
      for (final item in items)
        WardrobePiece(id: item.id, category: item.category),
    ], seed: seed);
    _generator = generator;
    _byId = {for (final item in items) item.id: item};
    return _stateAt(generator, index);
  }

  /// Moves to the next idea and saves the new position.
  Future<void> advance() async {
    final generator = _generator;
    final shown = state.value;
    if (generator == null || shown == null || shown.current == null) return;
    final index = shown.index + 1;
    _index = index;
    state = AsyncData(_stateAt(generator, index));
    await ref.read(settingsRepositoryProvider).setOutfitIndex(index);
  }

  OutfitDeckState _stateAt(OutfitGenerator generator, int index) =>
      OutfitDeckState(
        index: index,
        current: _view(generator.ideaAt(index)),
        next: _view(generator.ideaAt(index + 1)),
      );

  OutfitView? _view(OutfitIdea? idea) => idea == null
      ? null
      : OutfitView([for (final piece in idea.pieces) _byId[piece.id]!]);
}
