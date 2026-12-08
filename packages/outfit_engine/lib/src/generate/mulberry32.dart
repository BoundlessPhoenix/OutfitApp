const int _mask32 = 0xFFFFFFFF;

/// 32-bit wrapping multiply (JS `Math.imul`), split so no product exceeds 2^48.
int _mul32(int a, int b) {
  final low = a * (b & 0xFFFF);
  final high = (a * (b >>> 16)) & 0xFFFF;
  return (low + (high << 16)) & _mask32;
}

/// The murmur3 32-bit finalizer: a bijective mix of the low 32 bits of [h].
int fmix32(int h) {
  var x = h & _mask32;
  x ^= x >>> 16;
  x = _mul32(x, 0x85EBCA6B);
  x ^= x >>> 13;
  x = _mul32(x, 0xC2B2AE35);
  x ^= x >>> 16;
  return x;
}

/// The mulberry32 PRNG; the sequence for a seed never changes across SDKs.
final class Mulberry32 {
  Mulberry32(int seed) : _state = seed & _mask32;

  int _state;

  int nextUint32() {
    _state = (_state + 0x6D2B79F5) & _mask32;
    var t = _mul32(_state ^ (_state >>> 15), _state | 1);
    t = ((t + _mul32(t ^ (t >>> 7), t | 61)) & _mask32) ^ t;
    return t ^ (t >>> 14);
  }

  /// A value in `[0, n)`, by multiply-shift.
  int nextBelow(int n) {
    RangeError.checkValueInInterval(n, 1, 0x7FFFFFFF, 'n');
    return (nextUint32() * n) >> 32;
  }
}
