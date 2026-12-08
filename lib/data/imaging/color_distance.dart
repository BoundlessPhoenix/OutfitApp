import 'dart:typed_data';

// BT.601 full-range Y'CbCr with coefficients scaled by 256.
int lumaOf(int r, int g, int b) => (77 * r + 150 * g + 29 * b + 128) >> 8;

int cbOf(int r, int g, int b) =>
    _clampByte(((-43 * r - 85 * g + 128 * b + 128) >> 8) + 128);

int crOf(int r, int g, int b) =>
    _clampByte(((128 * r - 107 * g - 21 * b + 128) >> 8) + 128);

/// Interleaved Y'CbCr bytes for interleaved RGB bytes with [channels] each.
Uint8List rgbToYcc(Uint8List rgb, {int channels = 3}) {
  final pixels = rgb.length ~/ channels;
  final out = Uint8List(pixels * 3);
  for (var i = 0, s = 0, d = 0; i < pixels; i++, s += channels, d += 3) {
    final r = rgb[s];
    final g = rgb[s + 1];
    final b = rgb[s + 2];
    out[d] = lumaOf(r, g, b);
    out[d + 1] = cbOf(r, g, b);
    out[d + 2] = crOf(r, g, b);
  }
  return out;
}

/// sqrt(dY² + 2(dCb² + dCr²)) clamped to 255: shadows (luma) weigh less.
int colorDistance(int y1, int cb1, int cr1, int y2, int cb2, int cr2) {
  final dy = y1 - y2;
  final dcb = cb1 - cb2;
  final dcr = cr1 - cr2;
  return sqrtByte(dy * dy + 2 * (dcb * dcb + dcr * dcr));
}

/// [colorDistance] to a background colour, but a darker pixel whose chroma
/// is the background's dimmed to its luma (a shadow) counts dY at half.
int backgroundDistance(
  int y,
  int cb,
  int cr,
  int by,
  int bcb,
  int bcr,
  int chromaTolerance,
) {
  final dy = y - by;
  final dcb = cb - bcb;
  final dcr = cr - bcr;
  var luma = dy * dy;
  if (dy < 0) {
    // Chroma residuals against the dimmed background, scaled by by.
    final rcb = (cb - 128) * by - (bcb - 128) * y;
    final rcr = (cr - 128) * by - (bcr - 128) * y;
    final limit = chromaTolerance * by;
    if (rcb * rcb + rcr * rcr <= limit * limit) luma = luma ~/ 4;
  }
  return sqrtByte(luma + 2 * (dcb * dcb + dcr * dcr));
}

/// Floor square root of [v] (>= 0), clamped to 255.
int sqrtByte(int v) => v >= 65025 ? 255 : _sqrtTable[v];

final Uint8List _sqrtTable = () {
  final table = Uint8List(65025);
  for (var r = 0; r < 255; r++) {
    table.fillRange(r * r, (r + 1) * (r + 1), r);
  }
  return table;
}();

int _clampByte(int v) => v < 0 ? 0 : (v > 255 ? 255 : v);
