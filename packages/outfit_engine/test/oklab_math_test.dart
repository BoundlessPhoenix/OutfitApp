import 'dart:math' as math;

import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

void main() {
  test('isqrt is the exact floor square root', () {
    expect(isqrt(0), 0);
    for (final k in [for (var k = 1; k <= 5000; k++) k, 1 << 20, 1 << 31]) {
      expect(isqrt(k * k - 1), k - 1);
      expect(isqrt(k * k), k);
      expect(isqrt(k * k + 2 * k), k);
    }
  });

  test('hue100 is within 0.1 degree of atan2 across the OKLab range', () {
    var worst = 0;
    for (var a = -2048; a <= 2048; a += 16) {
      for (var b = -2048; b <= 2048; b += 16) {
        if (a == 0 && b == 0) continue;
        final hue = hue100(a, b);
        expect(hue, inInclusiveRange(0, 35999));
        final exact = (math.atan2(b, a) * 18000 / math.pi).round() % 36000;
        final gap = (hue - exact).abs();
        worst = math.max(worst, math.min(gap, 36000 - gap));
      }
    }
    expect(worst, lessThanOrEqualTo(10));
  });
}
