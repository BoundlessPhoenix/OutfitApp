import 'package:image/image.dart' as img;
import 'package:outfit_app/data/imaging/cutout_pipeline.dart';
import 'package:outfit_app/data/imaging/piece_analyzer.dart';
import 'package:outfit_engine/outfit_engine.dart';

import 'scenes.dart';

/// A scene's saved cutout, decoded from its display.png as the app reads it.
img.Image sceneCutout(SceneSpec Function() scene) =>
    img.decodePng(runCutout(renderScene(scene()).png()).display!)!;

/// Shared with the iPhone integration test; a change to [analyzeCutout] needs an [analysisVersion] bump.
final analysisPins = <String, (SceneSpec Function(), PieceAnalysis)>{
  'whiteOnDark': (
    whiteOnDark,
    PieceAnalysis(
      colors: const [MeasuredColor(l: 3917, a: -3, b: 27, share: 10000)],
      edge: 0,
      strong: 0,
      fragmentation: 0,
      aspect: 86,
      twoRun: 0,
      legs: 0,
      p3: false,
    ),
  ),
  'navyOnLight': (
    navyOnLight,
    PieceAnalysis(
      colors: const [MeasuredColor(l: 1217, a: -4, b: -318, share: 10000)],
      edge: 0,
      strong: 0,
      fragmentation: 0,
      aspect: 174,
      twoRun: 8347,
      legs: 8348,
      p3: false,
    ),
  ),
  'redOnGreen': (
    redOnGreen,
    PieceAnalysis(
      colors: const [MeasuredColor(l: 2171, a: 727, b: 333, share: 10000)],
      edge: 0,
      strong: 0,
      fragmentation: 0,
      aspect: 144,
      twoRun: 0,
      legs: 0,
      p3: false,
    ),
  ),
  'stripedTee': (
    stripedTee,
    PieceAnalysis(
      colors: const [
        MeasuredColor(l: 2205, a: 714, b: 319, share: 4500),
        MeasuredColor(l: 3857, a: 18, b: 32, share: 4495),
        MeasuredColor(l: 2979, a: 369, b: 121, share: 1004),
      ],
      edge: 1866,
      strong: 1430,
      fragmentation: 1656,
      aspect: 86,
      twoRun: 0,
      legs: 0,
      p3: false,
    ),
  ),
};
