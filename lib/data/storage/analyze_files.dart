import 'dart:io';
import 'dart:isolate';

import 'package:image/image.dart' as img;
import 'package:outfit_app/data/imaging/piece_analyzer.dart';
import 'package:outfit_engine/outfit_engine.dart';

typedef PieceAnalyzer = Future<List<PieceAnalysis?>> Function(
  List<String> absolutePaths,
);

/// Analyzes each cutout PNG in one worker isolate; null where a file can't be read or measured.
Future<List<PieceAnalysis?>> analyzeFiles(List<String> absolutePaths) =>
    Isolate.run(() => _analyzeAll(absolutePaths));

Future<List<PieceAnalysis?>> _analyzeAll(List<String> paths) async => [
  for (final path in paths) await _analyzeFile(path),
];

Future<PieceAnalysis?> _analyzeFile(String path) async {
  try {
    final cutout = img.decodePng(await File(path).readAsBytes());
    return cutout == null ? null : analyzeCutout(cutout);
  } catch (_) {
    return null;
  }
}
