import 'package:outfit_engine/src/model/clothing_category.dart';

/// One wardrobe item as the generator sees it.
final class WardrobePiece {
  const WardrobePiece({required this.id, required this.category});

  final String id;
  final ClothingCategory category;

  /// Body order: category, then id.
  static int compareBodyOrder(WardrobePiece a, WardrobePiece b) {
    final byCategory = a.category.index.compareTo(b.category.index);
    return byCategory != 0 ? byCategory : a.id.compareTo(b.id);
  }

  @override
  bool operator ==(Object other) =>
      other is WardrobePiece && other.id == id && other.category == category;

  @override
  int get hashCode => Object.hash(id, category);

  @override
  String toString() => 'WardrobePiece($id, ${category.name})';
}
