import 'package:outfit_engine/src/rules/garment_types.dart';

/// Int fields are the points of the matching `occasion.*` rule; 0 is off.
enum Occasion {
  everyday('Everyday', LevelRange(1, 2)),
  jobInterview('Job Interview', LevelRange(3, 4), loud: -3),
  dateNight('Date Night', LevelRange(2, 3)),
  rainyDay(
    'Rainy Day',
    LevelRange(1, 3),
    waterproof: 6,
    boots: 2,
    openShoes: -6,
  );

  const Occasion(
    this.label,
    this.level, {
    this.loud = 0,
    this.waterproof = 0,
    this.boots = 0,
    this.openShoes = 0,
  });

  final String label;
  final LevelRange level;
  final int loud;
  final int waterproof;
  final int boots;
  final int openShoes;
}
