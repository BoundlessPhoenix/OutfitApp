import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/imaging/cutout_pipeline.dart';
import 'package:outfit_app/data/storage/analyze_files.dart';
import 'package:path/path.dart' as p;

import '../imaging/analysis_pins.dart';
import '../imaging/scenes.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('analyze_files_test');
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test('keeps order and gives null for missing or unreadable files', () async {
    final display = p.join(dir.path, 'display.png');
    await File(display)
        .writeAsBytes(runCutout(renderScene(navyOnLight()).png()).display!);
    final text = p.join(dir.path, 'text.png');
    await File(text).writeAsString('not a picture');
    final missing = p.join(dir.path, 'missing.png');

    final (_, pinned) = analysisPins['navyOnLight']!;
    expect(await analyzeFiles([display, missing, text, dir.path, display]), [
      pinned,
      null,
      null,
      null,
      pinned,
    ]);
  });
}
