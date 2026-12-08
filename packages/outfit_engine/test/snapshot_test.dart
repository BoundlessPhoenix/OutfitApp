import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

import 'support/fixture_wardrobes.dart';

// A diff here is a behaviour change: bump rulesVersion, then regenerate with
// UPDATE_SNAPSHOTS=1 dart test packages/outfit_engine/test/snapshot_test.dart
const seeds = [0, 0xDEADBEEF];
const ideaCount = 20;

Map<String, Object?> snapshot(List<WardrobePiece> wardrobe) {
  final sorted = wardrobe.toList()..sort(WardrobePiece.compareBodyOrder);
  return {
    'rulesVersion': rulesVersion,
    'wardrobe': [for (final p in sorted) '${p.category.name} ${p.id}'],
    'runs': [for (final seed in seeds) _run(wardrobe, seed)],
  };
}

Map<String, Object?> _run(List<WardrobePiece> wardrobe, int seed) {
  final generator = SeededOutfitGenerator(wardrobe, seed: seed);
  return {
    'seed': seed,
    'ideas': [
      for (var i = 0; i < ideaCount; i++) generator.ideaAt(i)!.ids.join(' + '),
    ],
  };
}

void main() {
  late Uri fixturesDir;

  setUpAll(() async {
    final libraryUri = await Isolate.resolvePackageUri(
      Uri.parse('package:outfit_engine/outfit_engine.dart'),
    );
    fixturesDir = libraryUri!.resolve('../test/fixtures/');
  });

  for (final (name, wardrobe) in [
    ('capsule', capsuleWardrobe),
    ('dress', dressWardrobe),
  ]) {
    test('seeded generator snapshot: $name wardrobe', () {
      final file = File.fromUri(
        fixturesDir.resolve('seeded_generator_$name.json'),
      );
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
