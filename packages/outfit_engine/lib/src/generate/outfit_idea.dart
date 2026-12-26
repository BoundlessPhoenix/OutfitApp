import 'package:outfit_engine/src/generate/wardrobe_piece.dart';

/// One ranked outfit with the rule firings behind its score.
final class OutfitIdea {
  OutfitIdea(
    List<WardrobePiece> pieces, {
    required this.score,
    required this.poor,
    required List<Contribution> contributions,
  }) : pieces = List.unmodifiable(pieces),
       contributions = List.unmodifiable(contributions);

  /// In body order.
  final List<WardrobePiece> pieces;
  final int score;

  /// A poor pairing, ranked after every acceptable idea.
  final bool poor;

  /// Sum to [score].
  final List<Contribution> contributions;

  List<String> get ids => [for (final piece in pieces) piece.id];

  @override
  String toString() => 'OutfitIdea($score${poor ? ' poor' : ''}: $ids)';
}

/// One firing of a style rule, explained by a fixed sentence.
final class Contribution {
  const Contribution(this.rule, this.points, this.text);

  final String rule;
  final int points;
  final String text;

  @override
  String toString() => '${points > 0 ? '+' : ''}$points $rule: $text';
}
