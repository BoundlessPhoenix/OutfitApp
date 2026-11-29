import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

/// Guards the engine's purity: no Flutter, no platform or I/O libraries,
/// no clock, and no randomness anywhere under `lib/`.
void main() {
  late Directory packageRoot;

  setUpAll(() async {
    final libraryUri = await Isolate.resolvePackageUri(
      Uri.parse('package:outfit_engine/outfit_engine.dart'),
    );
    if (libraryUri == null) {
      fail('Could not resolve package:outfit_engine.');
    }
    // .../outfit_engine/lib/outfit_engine.dart -> .../outfit_engine/
    packageRoot = Directory.fromUri(libraryUri.resolve('..'));
  });

  List<File> libDartFiles() {
    final libDir = Directory.fromUri(packageRoot.uri.resolve('lib/'));
    return libDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
  }

  test('pubspec has no Flutter dependency', () {
    final pubspec = File.fromUri(packageRoot.uri.resolve('pubspec.yaml'))
        .readAsStringSync();
    expect(
      RegExp(r'sdk:\s*flutter').hasMatch(pubspec),
      isFalse,
      reason: 'pubspec.yaml must not depend on the Flutter SDK',
    );
    expect(
      RegExp(r'^\s*flutter:', multiLine: true).hasMatch(pubspec),
      isFalse,
      reason: 'pubspec.yaml must not declare a flutter dependency or section',
    );
  });

  test('lib/ contains Dart files to check', () {
    expect(libDartFiles(), isNotEmpty);
  });

  test('lib/ imports no Flutter, platform, or I/O libraries', () {
    const forbidden = [
      'package:flutter',
      'dart:ui',
      'dart:io',
      'dart:isolate',
      'dart:ffi',
      'dart:html',
      'dart:js_interop',
      'dart:mirrors',
    ];
    final directive = RegExp(
      r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
      multiLine: true,
    );
    final violations = <String>[];
    for (final file in libDartFiles()) {
      for (final match in directive.allMatches(file.readAsStringSync())) {
        final uri = match.group(1)!;
        for (final prefix in forbidden) {
          if (uri == prefix || uri.startsWith('$prefix/')) {
            violations.add('${file.path}: $uri');
          }
        }
      }
    }
    expect(violations, isEmpty);
  });

  test('lib/ uses no clock or randomness', () {
    const forbidden = ['DateTime.now(', 'Random('];
    final violations = <String>[];
    for (final file in libDartFiles()) {
      final source = file.readAsStringSync();
      for (final token in forbidden) {
        if (source.contains(token)) {
          violations.add('${file.path}: $token');
        }
      }
    }
    expect(violations, isEmpty);
  });
}
