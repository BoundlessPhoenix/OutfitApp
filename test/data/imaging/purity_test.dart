import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Keeps lib/data/imaging/ pure, integer-only Dart with no I/O or Flutter.
void main() {
  List<File> imagingFiles() =>
      Directory('lib/data/imaging')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  test('lib/data/imaging has files to check', () {
    expect(imagingFiles(), hasLength(greaterThanOrEqualTo(6)));
  });

  test('imports only allowed libraries', () {
    expect([
      for (final f in imagingFiles())
        for (final uri in deniedImports(f.readAsStringSync()))
          '${f.path}: $uri',
    ], isEmpty);
  });

  test('uses no forbidden APIs or floating point', () {
    expect([
      for (final f in imagingFiles())
        for (final v in forbiddenUses(f.readAsStringSync())) '${f.path}: $v',
    ], isEmpty);
  });

  group('guard self-check', () {
    const clean = '''
// Comments may say Random, DateTime.now(), math.pow(2, 3) or a / b.
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:outfit_app/data/imaging/cutout_params.dart';

const label = 'a/b Random';
int half(int v) => v ~/ 2;
int big(int a, int b) => math.max(a, b);
int root(int v) => sqrtByte(v);
''';

    test('a clean source passes', () {
      expect(deniedImports(clean), isEmpty);
      expect(forbiddenUses(clean), isEmpty);
    });

    test('a commented-out import is ignored', () {
      expect(deniedImports("// import 'dart:io';"), isEmpty);
    });

    const badImports = {
      'flutter': "import 'package:flutter/foundation.dart';",
      'cupertino_ui': "import 'package:cupertino_ui/cupertino_ui.dart';",
      'dart:io': "import 'dart:io';",
      'dart:isolate': "import 'dart:isolate';",
      'dart:ui': "import 'dart:ui';",
      'app code outside imaging': "import 'package:outfit_app/app/app.dart';",
      'relative path': "import '../storage/files.dart';",
      'export': "export 'package:path/path.dart';",
    };
    for (final MapEntry(:key, :value) in badImports.entries) {
      test('flags $key', () => expect(deniedImports(value), isNotEmpty));
    }

    const badUses = {
      'Random': 'final r = Random(1);',
      'DateTime': 'final t = DateTime.now();',
      'Stopwatch': 'final s = Stopwatch();',
      'Platform': 'final ios = Platform.isIOS;',
      'math.pow': 'final p = math.pow(2, 3);',
      'bare exp': 'final e = exp(1);',
      'log': 'final l = math.log(8);',
      'sin': 'final s = sin(0);',
      'sqrt': 'final s = math.sqrt(2);',
      'double': 'double scale = 0;',
      'toDouble': 'final d = 3.toDouble();',
      'division': 'final q = a / b;',
      'division assignment': 'q /= 2;',
      'code after a // inside a string': "final u = 'a//b'; final q = a / b;",
    };
    for (final MapEntry(:key, :value) in badUses.entries) {
      test('flags $key', () => expect(forbiddenUses(value), isNotEmpty));
    }
  });
}

const _allowedImports = {
  'dart:collection',
  'dart:math',
  'dart:typed_data',
  'package:image/image.dart',
};

List<String> deniedImports(String source) {
  final directive = RegExp(
    r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
    multiLine: true,
  );
  return [
    for (final m in directive.allMatches(_stripComments(source)))
      if (!_allowedImports.contains(m.group(1)) &&
          !m.group(1)!.startsWith('package:outfit_app/data/imaging/'))
        m.group(1)!,
  ];
}

final Map<String, RegExp> _forbidden = {
  'randomness': RegExp(r'\bRandom\b'),
  'clock': RegExp(r'\b(DateTime|Stopwatch)\b'),
  'platform': RegExp(r'\bPlatform\b'),
  'libm': RegExp(
    r'\b(pow|exp|log|log2|log10|sin|cos|tan|asin|acos|atan|atan2|sqrt)\s*\(',
  ),
  'floating point': RegExp(r'\b(double|toDouble)\b'),
  'division': RegExp(r'(?<!~)/'),
};

List<String> forbiddenUses(String source) {
  final code = _stripStrings(_stripComments(source));
  return [
    for (final MapEntry(:key, :value) in _forbidden.entries)
      if (value.hasMatch(code)) key,
  ];
}

String _stripComments(String source) => _scan(source, keepStrings: true);

String _stripStrings(String source) => _scan(source, keepStrings: false);

// Drops comments; keeps string literals or blanks them to ''.
String _scan(String source, {required bool keepStrings}) {
  final out = StringBuffer();
  var i = 0;
  final n = source.length;
  while (i < n) {
    if (source.startsWith('//', i)) {
      while (i < n && source[i] != '\n') {
        i++;
      }
    } else if (source.startsWith('/*', i)) {
      final end = source.indexOf('*/', i + 2);
      i = end < 0 ? n : end + 2;
      out.write(' ');
    } else if (source[i] == "'" || source[i] == '"') {
      final raw = i > 0 && source[i - 1] == 'r';
      final quote = source.startsWith(source[i] * 3, i)
          ? source[i] * 3
          : source[i];
      final start = i;
      i += quote.length;
      while (i < n && !source.startsWith(quote, i)) {
        i += (!raw && source[i] == r'\') ? 2 : 1;
      }
      i = i + quote.length > n ? n : i + quote.length;
      out.write(keepStrings ? source.substring(start, i) : "''");
    } else {
      out.write(source[i]);
      i++;
    }
  }
  return out.toString();
}
