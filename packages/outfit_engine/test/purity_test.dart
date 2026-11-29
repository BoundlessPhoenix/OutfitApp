import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

/// Guards the engine's purity: no runtime dependencies, no Flutter, no
/// platform or I/O libraries, no clock, no environment reads, and no
/// randomness anywhere under `lib/`.
///
/// The scanners are plain text checks, not a Dart parser. They are
/// deliberately conservative: when in doubt they flag, and a false positive
/// is fixed by rewording the code, never by loosening the guard. The
/// self-check group at the bottom feeds them known-bad snippets so the guard
/// can't pass vacuously.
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

  group('real package', () {
    test('pubspec has no runtime dependencies and no Flutter', () {
      final pubspec = File.fromUri(packageRoot.uri.resolve('pubspec.yaml'))
          .readAsStringSync();
      expect(pubspecViolations(pubspec), isEmpty);
    });

    test('lib/ contains Dart files to check', () {
      expect(libDartFiles(), isNotEmpty);
    });

    test('lib/ imports, exports, and parts only allowed URIs', () {
      final violations = <String>[
        for (final file in libDartFiles())
          for (final uri in deniedDirectiveUris(file.readAsStringSync()))
            '${file.path}: $uri',
      ];
      expect(violations, isEmpty);
    });

    test('lib/ uses no clock, randomness, environment, or platform', () {
      final violations = <String>[
        for (final file in libDartFiles())
          for (final api in forbiddenApiViolations(file.readAsStringSync()))
            '${file.path}: $api',
      ];
      expect(violations, isEmpty);
    });
  });

  group('guard self-check', () {
    const cleanSource = '''
/// Uses no DateTime.now(), Random, Stopwatch, or Platform; this doc comment
/// only describes the rules.
library;

import 'dart:math' as math;
import 'package:outfit_engine/outfit_engine.dart';
// import 'dart:io';
/* import 'package:flutter/foundation.dart'; Random() */
export 'src/rules/rules_version.dart';
part 'src/part.dart';

const int answer = 42;
int biggest(int a, int b) => math.max(a, b);
''';

    test('a clean source passes both scanners', () {
      expect(forbiddenApiViolations(cleanSource), isEmpty);
      expect(deniedDirectiveUris(cleanSource), isEmpty);
      expect(directiveUris(cleanSource), [
        'dart:math',
        'package:outfit_engine/outfit_engine.dart',
        'src/rules/rules_version.dart',
        'src/part.dart',
      ]);
    });

    const badApis = {
      'DateTime.now()': 'final t = DateTime.now();',
      'DateTime.now tear-off': 'final clock = DateTime.now;',
      'DateTime . now (spaced)': 'final t = DateTime . now();',
      'DateTime.timestamp()': 'final t = DateTime.timestamp();',
      'Random()': 'final r = Random(1);',
      'math.Random.secure()': 'final r = math.Random.secure();',
      'Stopwatch()': 'final s = Stopwatch()..start();',
      'String.fromEnvironment': "const x = String.fromEnvironment('X');",
      'bool.fromEnvironment': "const x = bool.fromEnvironment('X');",
      'Platform': 'final ios = Platform.isIOS;',
    };
    for (final entry in badApis.entries) {
      test('flags ${entry.key}', () {
        expect(forbiddenApiViolations(entry.value), isNotEmpty);
      });
    }

    test('a forbidden API after a comment on the same line is flagged', () {
      expect(
        forbiddenApiViolations('/* note */ final r = Random();'),
        isNotEmpty,
      );
    });

    test('a // inside a string does not hide code after it', () {
      expect(
        forbiddenApiViolations("final u = 'a//b'; final r = Random();"),
        isNotEmpty,
      );
    });

    const badDirectives = {
      'dart:io import': "import 'dart:io';",
      'dart:isolate import': "import 'dart:isolate';",
      'third-party package import':
          "import 'package:collection/collection.dart';",
      'flutter export': "export 'package:flutter/foundation.dart';",
      'part with a scheme': "part 'package:other/part.dart';",
      'conditional import, denied default':
          "import 'package:material_ui/material_ui.dart'\n"
          "    if (dart.library.io) 'src/io.dart';",
      'conditional import, denied branch':
          "import 'src/stub.dart'\n"
          "    if (dart.library.io) 'package:flutter/foundation.dart';",
      'reviewer experiment':
          "import 'package:material_ui/material_ui.dart' "
          "if (dart.library.io) 'package:flutter/foundation.dart';",
      'absolute path': "import '/etc/evil.dart';",
    };
    for (final entry in badDirectives.entries) {
      test('flags ${entry.key}', () {
        expect(deniedDirectiveUris(entry.value), isNotEmpty);
      });
    }

    test('flags only the denied URI of a conditional import', () {
      expect(
        deniedDirectiveUris(
          "import 'src/stub.dart' "
          "if (dart.library.io) 'package:flutter/foundation.dart';",
        ),
        ['package:flutter/foundation.dart'],
      );
    });

    const cleanPubspec = '''
name: outfit_engine
environment:
  sdk: ^3.14.0

# No runtime dependencies yet.
dev_dependencies:
  lints: ^6.1.0
  test: ^1.32.0
''';

    test('a clean pubspec passes', () {
      expect(pubspecViolations(cleanPubspec), isEmpty);
    });

    test('an explicitly empty dependencies map passes', () {
      expect(pubspecViolations('name: x\ndependencies: {}\n'), isEmpty);
      expect(pubspecViolations('name: x\ndependencies:\n'), isEmpty);
    });

    const badPubspecs = {
      'block dependencies': 'name: x\ndependencies:\n  collection: ^1.19.0\n',
      'inline dependencies': 'name: x\ndependencies: {collection: ^1.19.0}\n',
      'dependencies after comments':
          'name: x\ndependencies: # runtime\n  # pinned\n  collection: any\n',
      'flutter sdk dev dependency':
          'name: x\ndev_dependencies:\n  flutter_test:\n    sdk: flutter\n',
      'top-level flutter key':
          'name: x\nflutter:\n  uses-material-design: true\n',
    };
    for (final entry in badPubspecs.entries) {
      test('flags pubspec with ${entry.key}', () {
        expect(pubspecViolations(entry.value), isNotEmpty);
      });
    }
  });
}

/// Forbidden APIs, matched against `lib/` source with comments removed.
///
/// Each pattern matches the bare name, so calls, tear-offs, and named
/// constructors (`Random.secure()`) are all caught.
final Map<String, RegExp> forbiddenApis = {
  'clock (DateTime.now / DateTime.timestamp)': RegExp(
    r'\bDateTime\s*\.\s*(now|timestamp)\b',
  ),
  'randomness (Random)': RegExp(r'\bRandom\b'),
  'timing (Stopwatch)': RegExp(r'\bStopwatch\b'),
  'environment (.fromEnvironment)': RegExp(r'\.\s*fromEnvironment\b'),
  'platform (Platform)': RegExp(r'\bPlatform\b'),
};

/// The only URIs `lib/` may import, export, or include as a part.
///
/// The engine has no runtime dependencies. Adding one means editing this
/// list on purpose, together with `pubspec.yaml`.
const Set<String> allowedDartLibraries = {
  'dart:async',
  'dart:collection',
  'dart:convert',
  'dart:core',
  'dart:math',
  'dart:typed_data',
};

/// Package prefix that `lib/` may always import from (itself).
const String ownPackagePrefix = 'package:outfit_engine/';

/// Names of the [forbiddenApis] that occur in [source], outside comments.
List<String> forbiddenApiViolations(String source) {
  final code = stripComments(source);
  return [
    for (final entry in forbiddenApis.entries)
      if (entry.value.hasMatch(code)) entry.key,
  ];
}

/// Every quoted URI in every `import`, `export`, and `part` directive of
/// [source], in source order, including conditional-import URIs that follow
/// `if (...)`.
///
/// A directive runs from its keyword to the next `;`. Comments are removed
/// first, so commented-out directives are ignored. The rare
/// `if (dart.library.x == 'value')` form would report `value` as a URI and
/// fail closed.
List<String> directiveUris(String source) {
  final code = stripComments(source);
  final directive = RegExp(
    r'^\s*(?:import|export|part)\b([^;]*);',
    multiLine: true,
  );
  final quoted = RegExp(r'''['"]([^'"]*)['"]''');
  return [
    for (final match in directive.allMatches(code))
      for (final uri in quoted.allMatches(match.group(1)!)) uri.group(1)!,
  ];
}

/// Whether `lib/` may reference [uri]: an allowed `dart:` library, this
/// package, or a relative path.
bool isAllowedUri(String uri) {
  if (allowedDartLibraries.contains(uri)) return true;
  if (uri.startsWith(ownPackagePrefix)) return true;
  final parsed = Uri.tryParse(uri);
  return parsed != null &&
      !parsed.hasScheme &&
      !parsed.hasAuthority &&
      !uri.startsWith('/');
}

/// The directive URIs in [source] that are not allowed.
List<String> deniedDirectiveUris(String source) => [
  for (final uri in directiveUris(source))
    if (!isAllowedUri(uri)) uri,
];

/// Problems in a pubspec: a non-empty top-level `dependencies:` section, a
/// Flutter SDK dependency, or a `flutter:` key.
///
/// Plain-text parsing: `#` comments are dropped, a top-level key is a line
/// with no indentation, and a section's body is the indented lines below it.
List<String> pubspecViolations(String pubspec) {
  final lines = [
    for (final line in pubspec.split('\n'))
      line.replaceFirst(RegExp(r'(^|\s)#.*'), '').trimRight(),
  ];
  final violations = <String>[];

  for (var i = 0; i < lines.length; i++) {
    final match = RegExp(r'^dependencies\s*:(.*)$').firstMatch(lines[i]);
    if (match == null) continue;
    final inline = match.group(1)!.trim();
    final hasInline = inline.isNotEmpty && inline != '{}';
    final hasBlock = lines
        .skip(i + 1)
        .takeWhile((l) => l.isEmpty || l.startsWith(RegExp(r'\s')))
        .any((l) => l.trim().isNotEmpty);
    if (hasInline || hasBlock) {
      violations.add('declares runtime dependencies');
    }
  }

  final code = lines.join('\n');
  if (RegExp(r'\bsdk\s*:\s*flutter\b').hasMatch(code)) {
    violations.add('depends on the Flutter SDK');
  }
  if (RegExp(r'^\s*flutter\s*:', multiLine: true).hasMatch(code)) {
    violations.add('declares a flutter key');
  }
  return violations;
}

/// [source] with `//` line comments and `/* */` block comments (nested, as
/// Dart allows) removed. String literals are kept intact, so `//` inside a
/// string is not a comment, and URIs survive for [directiveUris].
///
/// Handles single, double, triple-quoted, and raw strings. Interpolations
/// containing quotes (`'${'x'}'`) are not tracked; the engine's `lib/` code
/// doesn't need them, and the worst case is a missed comment strip, which
/// only makes the scan stricter.
String stripComments(String source) {
  final out = StringBuffer();
  var i = 0;
  final n = source.length;
  while (i < n) {
    final c = source[i];
    final next = i + 1 < n ? source[i + 1] : '';
    if (c == '/' && next == '/') {
      while (i < n && source[i] != '\n') {
        i++;
      }
    } else if (c == '/' && next == '*') {
      var depth = 1;
      i += 2;
      while (i < n && depth > 0) {
        if (source.startsWith('/*', i)) {
          depth++;
          i += 2;
        } else if (source.startsWith('*/', i)) {
          depth--;
          i += 2;
        } else {
          i++;
        }
      }
      out.write(' ');
    } else if (c == "'" || c == '"') {
      final raw = i > 0 && source[i - 1] == 'r';
      final quote = source.startsWith(c * 3, i) ? c * 3 : c;
      final start = i;
      i += quote.length;
      while (i < n && !source.startsWith(quote, i)) {
        i += (!raw && source[i] == r'\') ? 2 : 1;
      }
      i += quote.length;
      out.write(source.substring(start, i > n ? n : i));
    } else {
      out.write(c);
      i++;
    }
  }
  return out.toString();
}
