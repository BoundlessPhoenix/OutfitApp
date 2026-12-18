import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/data/saved_outfits_repository.dart';
import 'package:outfit_app/data/wardrobe_repository.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/outfits/outfit_view.dart';

/// [id] is stable and route-safe, and is what unsave takes; [outfit] holds the pieces in body order.
typedef SavedOutfit = ({String id, OutfitView outfit});

/// Saved outfits, newest first. One whose piece is missing is left out.
final savedOutfitsProvider = StreamProvider<List<SavedOutfit>>((ref) async* {
  final repository = ref.watch(savedOutfitsRepositoryProvider);
  final items = await ref.watch(wardrobeItemsProvider.future);
  final byId = {for (final item in items) item.id: item};
  yield* repository.watchIds().map(
    (ids) => [
      for (final id in ids)
        if (_resolve(id, byId) case final outfit?) (id: id, outfit: outfit),
    ],
  );
});

/// How many shown saved outfits wear piece [pieceId]; 0 while they load.
final savedOutfitsWearingProvider = Provider.autoDispose.family<int, String>(
  (ref, pieceId) =>
      ref
          .watch(savedOutfitsProvider)
          .value
          ?.where((saved) => saved.outfit.ids.contains(pieceId))
          .length ??
      0,
);

OutfitView? _resolve(String id, Map<String, ClothingItem> byId) {
  final pieceIds = savedOutfitPieceIds(id);
  final pieces = [for (final pieceId in pieceIds) ?byId[pieceId]];
  return pieces.length == pieceIds.length
      ? OutfitView(pieces..sort(compareClothingItems))
      : null;
}
