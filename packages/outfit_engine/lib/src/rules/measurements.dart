import 'package:outfit_engine/src/model/piece_analysis.dart';

enum PatternLevel {
  solid('Solid'),
  mixed('Mixed'),
  patterned('Patterned');

  const PatternLevel(this.label);

  final String label;
}

/// Only [PatternLevel.patterned] counts in the pattern rules.
PatternLevel patternOf(PieceAnalysis analysis) {
  if (analysis.strong >= 1000) return .patterned;
  if (analysis.strong < 400 && analysis.edge < 1500) return .solid;
  return analysis.fragmentation >= 800 ? .patterned : .mixed;
}

enum BottomShape {
  shorts('Shorts'),
  fullLength('Full Length'),
  skirt('Skirt');

  const BottomShape(this.label);

  final String label;
}

/// For the debug view only: the type sets a piece's length for ranking.
BottomShape bottomShapeOf(PieceAnalysis analysis) {
  if (analysis.twoRun < 1200 && analysis.legs < 1000) return .skirt;
  return analysis.aspect >= 110 ? .fullLength : .shorts;
}
