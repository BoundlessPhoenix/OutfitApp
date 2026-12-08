import 'package:outfit_engine/src/generate/mulberry32.dart';
import 'package:outfit_engine/src/generate/outfit_generator.dart';
import 'package:outfit_engine/src/generate/outfit_idea.dart';
import 'package:outfit_engine/src/generate/wardrobe_piece.dart';
import 'package:outfit_engine/src/model/clothing_category.dart';

/// Random outfits from a wardrobe, reproducible for a given seed.
final class SeededOutfitGenerator implements OutfitGenerator {
  /// Only the low 32 bits of [seed] are used. Throws if an id has two categories.
  SeededOutfitGenerator(Iterable<WardrobePiece> wardrobe, {required int seed})
    : this._(_poolsById(wardrobe), seed & 0xFFFFFFFF);

  SeededOutfitGenerator._(this._pools, this.seed)
    : _bases = [
        if (_pools[ClothingCategory.bottom.index].isNotEmpty)
          ..._pools[ClothingCategory.top.index],
        ..._pools[ClothingCategory.dress.index],
      ];

  /// Redraws tried before a repeat of the previous idea is varied by hand.
  static const int maxAttempts = 8;

  final int seed;

  /// One id-sorted pool per category, indexed by `ClothingCategory.index`.
  final List<List<WardrobePiece>> _pools;

  /// Pieces that can anchor an outfit: dresses, and tops when bottoms exist.
  final List<WardrobePiece> _bases;

  final List<OutfitIdea> _ideas = [];

  @override
  OutfitIdea? ideaAt(int index) {
    RangeError.checkNotNegative(index, 'index');
    if (_bases.isEmpty) return null;
    while (_ideas.length <= index) {
      _ideas.add(_build(_ideas.length));
    }
    return _ideas[index];
  }

  static List<List<WardrobePiece>> _poolsById(Iterable<WardrobePiece> pieces) {
    final sorted = pieces.toList()
      ..sort((a, b) {
        final byId = a.id.compareTo(b.id);
        return byId != 0 ? byId : a.category.index.compareTo(b.category.index);
      });
    final pools = [for (final _ in ClothingCategory.values) <WardrobePiece>[]];
    WardrobePiece? last;
    for (final piece in sorted) {
      if (last != null && last.id == piece.id) {
        if (last.category != piece.category) {
          throw ArgumentError.value(
            piece.id,
            'wardrobe',
            'id in two categories',
          );
        }
        continue;
      }
      pools[piece.category.index].add(piece);
      last = piece;
    }
    return pools;
  }

  List<WardrobePiece> _pool(ClothingCategory category) =>
      _pools[category.index];

  OutfitIdea _build(int index) {
    final previous = index == 0 ? null : _ideas[index - 1];
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final idea = _draw(Mulberry32(_drawSeed(index, attempt)));
      if (idea != previous) return idea;
    }
    return _varyOneSlot(previous!);
  }

  int _drawSeed(int index, int attempt) =>
      fmix32(fmix32(fmix32(seed) ^ index) ^ attempt);

  OutfitIdea _draw(Mulberry32 rng) {
    WardrobePiece pick(List<WardrobePiece> pool) =>
        pool[rng.nextBelow(pool.length)];
    final base = pick(_bases);
    final shoes = _pool(ClothingCategory.shoes);
    final outerwear = _pool(ClothingCategory.outerwear);
    final accessories = _pool(ClothingCategory.accessory);
    // Draw order is part of the rules: changing it changes every idea.
    return OutfitIdea([
      base,
      if (base.category == ClothingCategory.top)
        pick(_pool(ClothingCategory.bottom)),
      if (shoes.isNotEmpty) pick(shoes),
      if (outerwear.isNotEmpty && rng.nextBelow(2) == 0) pick(outerwear),
      if (accessories.isNotEmpty && rng.nextBelow(2) == 0) pick(accessories),
    ]);
  }

  /// [repeat] with one slot changed; returned as is only if it's the sole outfit.
  OutfitIdea _varyOneSlot(OutfitIdea repeat) {
    final slots = List<WardrobePiece?>.filled(
      ClothingCategory.values.length,
      null,
    );
    for (final piece in repeat.pieces) {
      slots[piece.category.index] = piece;
    }
    final top = ClothingCategory.top.index;
    final dress = ClothingCategory.dress.index;
    final bottom = ClothingCategory.bottom.index;
    final shoes = ClothingCategory.shoes.index;
    final optional = [
      ClothingCategory.outerwear,
      ClothingCategory.accessory,
    ].where((category) => _pool(category).isNotEmpty);

    if (optional.isNotEmpty) {
      final slot = optional.first.index;
      slots[slot] = slots[slot] == null ? _pools[slot].first : null;
    } else if (_pools[shoes].length > 1) {
      slots[shoes] = _after(_pools[shoes], slots[shoes]!);
    } else if (_bases.length > 1) {
      final base = _after(_bases, slots[top] ?? slots[dress]!);
      final keptBottom = slots[bottom];
      slots[top] = slots[dress] = slots[bottom] = null;
      slots[base.category.index] = base;
      if (base.category == ClothingCategory.top) {
        slots[bottom] = keptBottom ?? _pools[bottom].first;
      }
    } else if (slots[bottom] != null && _pools[bottom].length > 1) {
      slots[bottom] = _after(_pools[bottom], slots[bottom]!);
    }
    return OutfitIdea(slots.nonNulls);
  }

  static WardrobePiece _after(List<WardrobePiece> pool, WardrobePiece piece) =>
      pool[(pool.indexOf(piece) + 1) % pool.length];
}
