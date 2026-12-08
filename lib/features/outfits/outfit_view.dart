import 'package:flutter/foundation.dart';
import 'package:outfit_app/domain/clothing_item.dart';

/// One outfit idea's pieces in body order; equal when the piece ids match.
@immutable
final class OutfitView {
  OutfitView(Iterable<ClothingItem> pieces)
    : pieces = List.unmodifiable(pieces);

  final List<ClothingItem> pieces;

  List<String> get ids => [for (final piece in pieces) piece.id];

  @override
  bool operator ==(Object other) =>
      other is OutfitView && listEquals(other.ids, ids);

  @override
  int get hashCode => Object.hashAll(ids);

  @override
  String toString() => 'OutfitView(${ids.join(', ')})';
}
