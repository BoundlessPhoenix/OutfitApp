import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// Stores categories as pinned codes, so renaming an enum value never breaks old rows.
class ClothingCategoryConverter
    extends TypeConverter<ClothingCategory, String> {
  const ClothingCategoryConverter();

  @override
  ClothingCategory fromSql(String fromDb) => switch (fromDb) {
    'outerwear' => ClothingCategory.outerwear,
    'top' => ClothingCategory.top,
    'dress' => ClothingCategory.dress,
    'bottom' => ClothingCategory.bottom,
    'shoes' => ClothingCategory.shoes,
    'accessory' => ClothingCategory.accessory,
    _ => throw FormatException('Unknown clothing category code', fromDb),
  };

  @override
  String toSql(ClothingCategory value) => switch (value) {
    ClothingCategory.outerwear => 'outerwear',
    ClothingCategory.top => 'top',
    ClothingCategory.dress => 'dress',
    ClothingCategory.bottom => 'bottom',
    ClothingCategory.shoes => 'shoes',
    ClothingCategory.accessory => 'accessory',
  };
}

/// Stores a piece's measurements as compact JSON; NULL or malformed JSON reads as not analyzed.
class PieceAnalysisConverter extends TypeConverter<PieceAnalysis?, String?> {
  const PieceAnalysisConverter();

  @override
  PieceAnalysis? fromSql(String? fromDb) {
    if (fromDb == null) return null;
    final Object? json;
    try {
      json = jsonDecode(fromDb);
    } on FormatException {
      return null;
    }
    if (json case <String, Object?>{
      'colors': final List<Object?> colors,
      'edge': final int edge,
      'strong': final int strong,
      'frag': final int fragmentation,
      'aspect': final int aspect,
      'twoRun': final int twoRun,
      'legs': final int legs,
      'profile': final profile && ('srgb' || 'p3'),
    }) {
      final measured = [
        for (final color in colors)
          if (color case <String, Object?>{
            'l': final int l && >= 0,
            'a': final int a,
            'b': final int b,
            'share': final int share && > 0,
          })
            MeasuredColor(l: l, a: a, b: b, share: share),
      ];
      if (measured.length != colors.length) return null;
      return PieceAnalysis(
        colors: measured,
        edge: edge,
        strong: strong,
        fragmentation: fragmentation,
        aspect: aspect,
        twoRun: twoRun,
        legs: legs,
        p3: profile == 'p3',
      );
    }
    return null;
  }

  @override
  String? toSql(PieceAnalysis? value) => value == null
      ? null
      : jsonEncode({
          'colors': [
            for (final c in value.colors)
              {'l': c.l, 'a': c.a, 'b': c.b, 'share': c.share},
          ],
          'edge': value.edge,
          'strong': value.strong,
          'frag': value.fragmentation,
          'aspect': value.aspect,
          'twoRun': value.twoRun,
          'legs': value.legs,
          'profile': value.p3 ? 'p3' : 'srgb',
        });
}
