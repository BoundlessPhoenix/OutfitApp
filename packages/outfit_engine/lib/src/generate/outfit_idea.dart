import 'package:outfit_engine/src/generate/wardrobe_piece.dart';

/// One suggested outfit; pieces are kept in body order and compared by id.
final class OutfitIdea {
  OutfitIdea(Iterable<WardrobePiece> pieces)
    : pieces = List.unmodifiable(
        pieces.toList()..sort(WardrobePiece.compareBodyOrder),
      );

  final List<WardrobePiece> pieces;

  List<String> get ids => [for (final piece in pieces) piece.id];

  @override
  bool operator ==(Object other) {
    if (other is! OutfitIdea || other.pieces.length != pieces.length) {
      return false;
    }
    for (var i = 0; i < pieces.length; i++) {
      if (other.pieces[i].id != pieces[i].id) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(ids);

  @override
  String toString() => 'OutfitIdea(${ids.join(', ')})';
}
