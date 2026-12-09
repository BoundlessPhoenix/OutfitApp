import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'scenes.dart';

int _fnv1a(Uint8List bytes) {
  var hash = 0x811c9dc5;
  for (final b in bytes) {
    hash = ((hash ^ b) * 0x01000193) & 0xffffffff;
  }
  return hash;
}

// Pins the generator, so a mask hash change on CI points at the pipeline.
void main() {
  test('the LCG sequence is pinned', () {
    final lcg = Lcg(1);
    expect(
      [lcg.next(), lcg.next(), lcg.next()],
      [1015568748, 1586005467, 2165703038],
    );
    expect([for (var i = 0; i < 5; i++) lcg.below(10)], [7, 0, 3, 7, 5]);
  });

  test('scene pixels and truth are pinned', () {
    final scene = renderScene(harshLight());
    expect(scene.channels, 3);
    expect(
      [_fnv1a(scene.pixels), _fnv1a(scene.truth)],
      [437178962, 3141554217],
    );
  });

  test('truth covers the garment and nothing else', () {
    final scene = renderScene(whiteOnDark());
    expect(scene.truth[360 * 960 + 480], 1);
    expect(scene.truth[0], 0);
    expect(scene.truth[719 * 960 + 959], 0);
  });
}
