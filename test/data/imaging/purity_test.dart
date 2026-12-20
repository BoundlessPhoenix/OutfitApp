import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Keeps lib/data/imaging/ pure, integer-only Dart with no I/O or Flutter.
void main() {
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
    const clean = r'''
// Comments may say Random, DateTime.now(), math.pow(2, 3), 0.5 or a / b.
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:outfit_app/data/imaging/cutout_params.dart';

const label = 'a/b Random 1.5';
const hash = 0x1e5;
int half(int v) => v ~/ 2;
int big(int a, int b) => math.max(a, b);
int root(int v) => sqrtByte(v);
int channels(img.Image i) => i.numChannels;
String text(int a, int b) => '${a ~/ b} of $b, ${'x/y'}';
''';

    test('a clean source passes', () {
      expect(deniedImports(clean), isEmpty);
      expect(forbiddenUses(clean), isEmpty);
    });

    test('a commented-out import is ignored', () {
      expect(deniedImports("// import 'dart:io';"), isEmpty);
    });

    test('files in subfolders are checked too', () {
      final dir = Directory.systemTemp.createTempSync('purity');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/a.dart').writeAsStringSync('');
      File('${dir.path}/sub/b.dart').createSync(recursive: true);
      expect(
        [for (final f in imagingFiles(dir.path)) f.uri.pathSegments.last],
        ['a.dart', 'b.dart'],
      );
    });

    test('every URI of a conditional import is checked', () {
      expect(
        deniedImports(
          "import 'package:outfit_app/data/imaging/a.dart'\n"
          "    if (dart.library.io) 'dart:io';",
        ),
        ['dart:io'],
      );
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
      'num': 'num total = 0;',
      'round': 'final r = v.round();',
      'floor': 'final f = v.floor();',
      'double literal': 'final h = 0.5;',
      'leading-dot literal': 'final q = .25;',
      'exponent literal': 'const big = 1e6;',
      'division': 'final q = a / b;',
      'division assignment': 'q /= 2;',
      'division in an interpolation': r"final s = 'x${a / b}';",
      'division in a nested interpolation': r"""final s = "${'${a / b}'}";""",
      'code after a // inside a string': "final u = 'a//b'; final q = a / b;",
    };
    for (final MapEntry(:key, :value) in badUses.entries) {
      test('flags $key', () => expect(forbiddenUses(value), isNotEmpty));
    }
  });
}

/// Dart files under [root], subfolders included, in path order.
List<File> imagingFiles([String root = 'lib/data/imaging']) =>
    Directory(root)
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

const _allowedImports = {
  'dart:collection',
  'dart:math',
  'dart:typed_data',
  'package:image/image.dart',
  'package:outfit_engine/outfit_engine.dart',
};

List<String> deniedImports(String source) {
  final directive = RegExp(
    r'^\s*(?:import|export|part)\b([^;]*)',
    multiLine: true,
  );
  final uri = RegExp(r'''['"]([^'"]+)['"]''');
  return [
    for (final d in directive.allMatches(_stripComments(source)))
      for (final m in uri.allMatches(d.group(1)!))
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
  'floating point': RegExp(r'\b(double|toDouble|num)\b'),
  'rounding': RegExp(r'\.(round|floor|ceil|truncate)\w*\s*\('),
  'double literal': RegExp(
    r'(?<![\w.$])(\d+\.\d+|\.\d+|\d+(\.\d+)?[eE][+-]?\d+)',
  ),
  'division': RegExp(r'(?<!~)/'),
};

List<String> forbiddenUses(String source) {
  final code = _stripStrings(_stripComments(source));
  return [
    for (final MapEntry(:key, :value) in _forbidden.entries)
      if (value.hasMatch(code)) key,
  ];
}

String _stripComments(String source) =>
    _Scanner(source, keepStrings: true).run();

String _stripStrings(String source) =>
    _Scanner(source, keepStrings: false).run();

// Drops comments; keeps string literals, or blanks them to '' followed by
// the code of their ${} interpolations.
final class _Scanner {
  _Scanner(this.source, {required this.keepStrings});

  final String source;
  final bool keepStrings;
  var _i = 0;

  String run() {
    final out = StringBuffer();
    _code(out, untilBrace: false);
    return out.toString();
  }

  void _code(StringBuffer out, {required bool untilBrace}) {
    final n = source.length;
    var depth = 0;
    while (_i < n) {
      final c = source[_i];
      if (source.startsWith('//', _i)) {
        while (_i < n && source[_i] != '\n') {
          _i++;
        }
      } else if (source.startsWith('/*', _i)) {
        final end = source.indexOf('*/', _i + 2);
        _i = end < 0 ? n : end + 2;
        out.write(' ');
      } else if (c == "'" || c == '"') {
        _string(out);
      } else {
        if (untilBrace && c == '}' && depth == 0) {
          _i++;
          return;
        }
        if (c == '{') depth++;
        if (c == '}') depth--;
        out.write(c);
        _i++;
      }
    }
  }

  void _string(StringBuffer out) {
    final n = source.length;
    final raw = _i > 0 && source[_i - 1] == 'r';
    final quote = source.startsWith(source[_i] * 3, _i)
        ? source[_i] * 3
        : source[_i];
    final start = _i;
    final interpolated = StringBuffer();
    _i += quote.length;
    while (_i < n && !source.startsWith(quote, _i)) {
      if (!raw && source.startsWith(r'${', _i)) {
        _i += 2;
        interpolated.write(' ');
        _code(interpolated, untilBrace: true);
        interpolated.write(' ');
      } else {
        _i += (!raw && source[_i] == r'\') ? 2 : 1;
      }
    }
    _i = _i + quote.length > n ? n : _i + quote.length;
    out.write(keepStrings ? source.substring(start, _i) : "''$interpolated");
  }
}
