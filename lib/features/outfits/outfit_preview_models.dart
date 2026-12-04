import 'package:flutter/widgets.dart';

/// Where a piece sits on the body; declaration order is top-to-bottom display order.
enum PieceSlot {
  outerwear('Outerwear'),
  top('Top'),
  bottom('Bottom'),
  shoes('Shoes'),
  accessory('Accessory');

  const PieceSlot(this.label);
  final String label;
}

/// Placeholder silhouette drawn for a piece until real photos exist.
enum PieceShape {
  jacket,
  tee,
  shirt,
  sweater,
  trousers,
  skirt,
  sneakers,
  boots,
  dressShoes,
  bag,
}

@immutable
class SamplePiece {
  const SamplePiece({
    required this.name,
    required this.slot,
    required this.shape,
    required this.color,
  });

  final String name;
  final PieceSlot slot;
  final PieceShape shape;
  final Color color;
}

@immutable
class SampleOutfit {
  const SampleOutfit({required this.pieces, required this.reasons});

  final List<SamplePiece> pieces;
  final List<String> reasons;

  List<SamplePiece> get piecesInBodyOrder => [...pieces]
    ..sort((a, b) {
      final bySlot = a.slot.index.compareTo(b.slot.index);
      return bySlot != 0 ? bySlot : a.name.compareTo(b.name);
    });
}

@immutable
class SampleOccasion {
  const SampleOccasion({required this.label, required this.outfits});

  final String label;
  final List<SampleOutfit> outfits;
}
