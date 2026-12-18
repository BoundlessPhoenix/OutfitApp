import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

typedef FileHasher = Future<List<String?>> Function(List<String> absolutePaths);

/// SHA-256 of [bytes] as 64 lowercase hex characters.
String photoHash(List<int> bytes) => sha256.convert(bytes).toString();

/// Hashes each file in one worker isolate; null where a file can't be read.
Future<List<String?>> hashFiles(List<String> absolutePaths) async {
  if (absolutePaths.isEmpty) return const [];
  final paths = List<String>.of(absolutePaths);
  return Isolate.run(() => _hashAll(paths));
}

Future<List<String?>> _hashAll(List<String> paths) async => [
  for (final path in paths) await _hashFile(path),
];

Future<String?> _hashFile(String path) async {
  try {
    return photoHash(await File(path).readAsBytes());
  } on FileSystemException {
    return null;
  }
}
