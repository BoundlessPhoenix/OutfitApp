import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/data/saved_outfits_repository.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/outfits/occasions.dart';
import 'package:outfit_app/features/outfits/outfit_view.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// The deck's place in the ranking; [current] is null when no outfit is possible.
@immutable
final class OutfitDeckState {
  /// Ranks the typed [items] for [occasion], starting at the best idea not [saved].
  factory OutfitDeckState({
    required List<ClothingItem> items,
    required Occasion occasion,
    required Set<String> saved,
  }) {
    final ranking = OutfitRanking([
      for (final item in items)
        if (item.type case final type?)
          WardrobePiece(id: item.id, type: type, analysis: item.analysis),
    ], occasion);
    return OutfitDeckState._(
      ranking,
      {for (final item in items) item.id: item},
      saved,
      _unsavedFrom(ranking, saved, 0),
    );
  }

  OutfitDeckState._(this._ranking, this._byId, this._saved, this._index)
    : current = _view(_ranking.ideaAt(_index), _byId),
      next = _view(
        _ranking.ideaAt(_unsavedFrom(_ranking, _saved, _index + 1)),
        _byId,
      );

  final OutfitRanking _ranking;
  final Map<String, ClothingItem> _byId;
  final Set<String> _saved;
  final int _index;
  final OutfitView? current;
  final OutfitView? next;

  /// The next idea that isn't saved, saving [current] first if [saving].
  OutfitDeckState advanced({bool saving = false}) {
    final saved = {..._saved, if (saving) savedOutfitId(current!.ids)};
    return OutfitDeckState._(
      _ranking,
      _byId,
      saved,
      _unsavedFrom(_ranking, saved, _index + 1),
    );
  }

  /// The first idea from [from] on, wrapping, that isn't saved; [from] itself when all are.
  static int _unsavedFrom(OutfitRanking ranking, Set<String> saved, int from) {
    final ideas = ranking.ideas;
    for (var i = 0; i < ideas.length; i++) {
      final at = (from + i) % ideas.length;
      if (!saved.contains(savedOutfitId(ideas[at].ids))) return at;
    }
    return ideas.isEmpty ? 0 : from % ideas.length;
  }

  static OutfitView? _view(OutfitIdea? idea, Map<String, ClothingItem> byId) =>
      idea == null
      ? null
      : OutfitView([
          for (final piece in idea.pieces) byId[piece.id]!,
        ], idea: idea);
}

final outfitDeckProvider =
    AsyncNotifierProvider<OutfitDeckController, OutfitDeckState>(
      OutfitDeckController.new,
    );

/// Outfits for the chosen occasion, best first; every rebuild starts at the best unsaved one.
class OutfitDeckController extends AsyncNotifier<OutfitDeckState> {
  @override
  Future<OutfitDeckState> build() async {
    // The notifier's own `ref` always points at the newest build, so keep this one.
    final buildRef = ref;
    final occasion = ref.watch(selectedOccasionProvider);
    final saves = ref.watch(savedOutfitsRepositoryProvider);
    final items = await ref.watch(wardrobeItemsProvider.future);
    final saved = await saves.ids();
    if (!buildRef.mounted) throw const _SupersededBuild();
    return OutfitDeckState(items: items, occasion: occasion, saved: saved);
  }

  void advance() {
    final shown = state.value;
    if (shown?.current == null) return;
    state = AsyncData(shown!.advanced());
  }

  /// Saves the shown outfit and moves on without waiting for the write.
  Future<void> save() async {
    final shown = state.value;
    final ids = shown?.current?.ids;
    if (shown == null || ids == null) return;
    state = AsyncData(shown.advanced(saving: true));
    try {
      await ref.read(savedOutfitsRepositoryProvider).save(ids);
    } on Exception catch (error) {
      debugPrint('Outfit not saved: $error');
    }
  }
}

/// Ends a build a newer one replaced; Riverpod discards its result.
final class _SupersededBuild implements Exception {
  const _SupersededBuild();
}
