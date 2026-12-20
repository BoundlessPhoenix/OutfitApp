import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

import 'support/fixture_wardrobes.dart';

// A diff here is a behaviour change: bump rulesVersion, then regenerate with
// UPDATE_SNAPSHOTS=1 dart test packages/outfit_engine/test/snapshot_test.dart
const ideaCount = 20;

Map<String, Object?> snapshot(List<WardrobePiece> wardrobe) => {
  'rulesVersion': rulesVersion,
  'wardrobe': [
    for (final piece in wardrobe.toList()..sort(WardrobePiece.compareBodyOrder))
      '${piece.id}: ${[piece.type.label, if (piece.analysis case final analysis?) namedColors(analysis).first.name.label].join(', ')}',
  ],
  for (final occasion in Occasion.values)
    occasion.name: [
      for (final idea in OutfitRanking(
        wardrobe,
        occasion,
      ).ideas.take(ideaCount))
        '${idea.score}${idea.poor ? ' poor' : ''}: ${idea.ids.join(' + ')} | '
            '${[for (final c in idea.contributions) '${c.rule} ${c.points}'].join(', ')}',
    ],
};

void main() {
  late Uri fixturesDir;

  setUpAll(() async {
    final libraryUri = await Isolate.resolvePackageUri(
      Uri.parse('package:outfit_engine/outfit_engine.dart'),
    );
    fixturesDir = libraryUri!.resolve('../test/fixtures/');
  });

  for (final (name, wardrobe) in [
    ('menswear', menswear),
    ('womenswear', womenswear),
    ('mixed', mixed),
  ]) {
    test('ranking snapshot: $name wardrobe', () {
      final file = File.fromUri(fixturesDir.resolve('ranking_$name.json'));
      final actual = snapshot(wardrobe);
      if (Platform.environment['UPDATE_SNAPSHOTS'] == '1') {
        file.writeAsStringSync(
          '${const JsonEncoder.withIndent('  ').convert(actual)}\n',
        );
      }
      expect(file.existsSync(), isTrue, reason: 'missing ${file.path}');
      expect(actual, jsonDecode(file.readAsStringSync()));
    });
  }
}
