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
  });

  final String id;
  final ClothingCategory category;
  final String imagePath;
  final String thumbnailPath;
  final String originalPath;
  final DateTime createdAt;
  final DateTime updatedAt;

  ClothingItem copyWith({
    ClothingCategory? category,
    String? imagePath,
    String? thumbnailPath,
    String? originalPath,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ClothingItem(
      id: id,
      category: category ?? this.category,
      imagePath: imagePath ?? this.imagePath,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      originalPath: originalPath ?? this.originalPath,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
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
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    category,
    imagePath,
    thumbnailPath,
    originalPath,
    createdAt,
    updatedAt,
  );

  @override
  String toString() => 'ClothingItem($id, ${category.name})';
}
