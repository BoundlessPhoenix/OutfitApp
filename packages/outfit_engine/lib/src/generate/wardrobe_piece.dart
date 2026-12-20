import 'package:outfit_engine/src/model/clothing_category.dart';
import 'package:outfit_engine/src/model/piece_analysis.dart';
import 'package:outfit_engine/src/rules/garment_types.dart';

/// One typed wardrobe item as the engine sees it.
final class WardrobePiece {
  const WardrobePiece({required this.id, required this.type, this.analysis});

  final String id;
  final GarmentType type;

  /// Null until the photo is measured: the piece's colors are unknown.
  final PieceAnalysis? analysis;

  ClothingCategory get category => type.category;

  /// Body order: category, then id.
  static int compareBodyOrder(WardrobePiece a, WardrobePiece b) {
    final byCategory = a.category.index.compareTo(b.category.index);
    return byCategory != 0 ? byCategory : a.id.compareTo(b.id);
  }
}
