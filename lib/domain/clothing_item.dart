import 'package:flutter/foundation.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// A wardrobe piece. Paths are POSIX-style and relative to the storage root.
@immutable
final class ClothingItem {
  const ClothingItem({
    required this.id,
    required this.category,
    required this.imagePath,
    required this.thumbnailPath,
    required this.originalPath,
    required this.createdAt,
    required this.updatedAt,
    this.typeCode,
    this.analysis,
    this.analysisVersion,
  });

  final String id;
  final ClothingCategory category;
  final String imagePath;
  final String thumbnailPath;
  final String originalPath;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Unknown or another category's code reads as untyped.
  final String? typeCode;
  final PieceAnalysis? analysis;
  final int? analysisVersion;

  GarmentType? get type => GarmentType.lookup(category, typeCode);

  ClothingItem copyWith({
    ClothingCategory? category,
    String? imagePath,
    String? thumbnailPath,
    String? originalPath,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? typeCode,
    PieceAnalysis? analysis,
    int? analysisVersion,
  }) {
    return ClothingItem(
      id: id,
      category: category ?? this.category,
      imagePath: imagePath ?? this.imagePath,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      originalPath: originalPath ?? this.originalPath,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      typeCode: typeCode ?? this.typeCode,
      analysis: analysis ?? this.analysis,
      analysisVersion: analysisVersion ?? this.analysisVersion,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ClothingItem &&
      other.id == id &&
      other.category == category &&
      other.imagePath == imagePath &&
      other.thumbnailPath == thumbnailPath &&
      other.originalPath == originalPath &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.typeCode == typeCode &&
      other.analysis == analysis &&
      other.analysisVersion == analysisVersion;

  @override
  int get hashCode => Object.hash(
    id,
    category,
    imagePath,
    thumbnailPath,
    originalPath,
    createdAt,
    updatedAt,
    typeCode,
    analysis,
    analysisVersion,
  );

  @override
  String toString() => 'ClothingItem($id, ${category.name}, $typeCode)';
}
