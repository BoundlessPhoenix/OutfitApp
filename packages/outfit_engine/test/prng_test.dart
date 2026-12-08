import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

// Expected values come from the canonical JavaScript mulberry32 and murmur3
// fmix32 (Math.imul), run under Node.
void main() {
  group('Mulberry32 known answers', () {
    const expected = {
      0: [1144304738, 1416247, 958946056, 627933444, 2007157716],
      1: [2693262067, 11749833, 2265367787, 4213581821, 4159151403],
      0xDEADBEEF: [4043151706, 1147597007, 3315858022, 1538288752, 2042435954],
      0xFFFFFFFF: [3850105811, 813802916, 3073704848, 4054706436, 3630262831],
    };
    for (final MapEntry(key: seed, value: outputs) in expected.entries) {
      test('seed $seed', () {
        final rng = Mulberry32(seed);
        expect([for (var i = 0; i < 5; i++) rng.nextUint32()], outputs);
      });
    }

    test('only the low 32 bits of the seed matter', () {
      List<int> firstFive(int seed) {
        final rng = Mulberry32(seed);
        return [for (var i = 0; i < 5; i++) rng.nextUint32()];
      }

      expect(firstFive(-1), firstFive(0xFFFFFFFF));
      expect(firstFive(0x100000001), firstFive(1));
    });
  });

  test('fmix32 known answers', () {
    expect([0, 1, 2, 0xDEADBEEF, 0xFFFFFFFF].map(fmix32), [
      0,
      1364076727,
      821347078,
      233162409,
      2180083513,
    ]);
    expect(fmix32(-1), fmix32(0xFFFFFFFF));
  });

  group('nextBelow', () {
    test('is multiply-shift on nextUint32', () {
      final a = Mulberry32(1);
      final b = Mulberry32(1);
      for (var i = 0; i < 100; i++) {
        expect(a.nextBelow(7), (b.nextUint32() * 7) >> 32);
      }
    });

    test('stays in range and reaches every value', () {
      final rng = Mulberry32(42);
      final seen = <int>{};
      for (var i = 0; i < 1000; i++) {
        final value = rng.nextBelow(5);
        expect(value, inInclusiveRange(0, 4));
        seen.add(value);
      }
      expect(seen, hasLength(5));
      expect(Mulberry32(9).nextBelow(1), 0);
    });

    test('rejects an empty or too-large range', () {
      expect(() => Mulberry32(0).nextBelow(0), throwsRangeError);
      expect(() => Mulberry32(0).nextBelow(0x80000000), throwsRangeError);
    });
  });
}
