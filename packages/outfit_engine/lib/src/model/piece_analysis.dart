/// OKLab x4096, plus the share of interior pixels in basis points.
final class MeasuredColor {
  const MeasuredColor({
    required this.l,
    required this.a,
    required this.b,
    required this.share,
  });

  final int l;
  final int a;
  final int b;
  final int share;

  @override
  bool operator ==(Object other) =>
      other is MeasuredColor &&
      other.l == l &&
      other.a == a &&
      other.b == b &&
      other.share == share;

  @override
  int get hashCode => Object.hash(l, a, b, share);

  @override
  String toString() => 'MeasuredColor(l: $l, a: $a, b: $b, share: $share)';
}

/// Raw photo measurements of a piece; the engine interprets them.
final class PieceAnalysis {
  PieceAnalysis({
    required List<MeasuredColor> colors,
    required this.edge,
    required this.strong,
    required this.fragmentation,
    required this.aspect,
    required this.twoRun,
    required this.legs,
    required this.p3,
  }) : colors = List.unmodifiable(colors);

  /// Biggest first, each at least 5%, at most 4.
  final List<MeasuredColor> colors;

  /// Basis points of neighbour pairs with an OKLab step over 0.06 / 0.12.
  final int edge;
  final int strong;

  /// x100: one blob is about 100.
  final int fragmentation;

  /// Silhouette height x100 ~/ width.
  final int aspect;

  /// Basis points of rows with 2+ runs / of the leg stretch above the hem.
  final int twoRun;
  final int legs;

  /// The photo was Display P3 and was converted to sRGB before measuring.
  final bool p3;

  @override
  bool operator ==(Object other) {
    if (other is! PieceAnalysis || other.colors.length != colors.length) {
      return false;
    }
    for (var i = 0; i < colors.length; i++) {
      if (other.colors[i] != colors[i]) return false;
    }
    return other.edge == edge &&
        other.strong == strong &&
        other.fragmentation == fragmentation &&
        other.aspect == aspect &&
        other.twoRun == twoRun &&
        other.legs == legs &&
        other.p3 == p3;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(colors),
    edge,
    strong,
    fragmentation,
    aspect,
    twoRun,
    legs,
    p3,
  );

  @override
  String toString() =>
      'PieceAnalysis(colors: $colors, edge: $edge, strong: $strong, '
      'fragmentation: $fragmentation, aspect: $aspect, twoRun: $twoRun, '
      'legs: $legs, p3: $p3)';
}
