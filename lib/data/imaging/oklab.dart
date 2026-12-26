import 'dart:typed_data';

import 'package:outfit_app/data/imaging/srgb_table.dart';

/// OKLab's M1 (linear sRGB to LMS) x4096; each row sums to 4096.
const srgbToLms = [
  [1688, 2197, 211],
  [868, 2788, 440],
  [362, 1154, 2580],
];

/// M1 times linear Display P3 to linear sRGB, x4096; rows sum to 4096, no entry is negative.
const p3ToLms = [
  [1972, 1893, 231],
  [937, 2676, 483],
  [344, 918, 2834],
];

// Cube roots of 0 to 65536 (1.0 = 65536) with 1.0 = 4096, by integer search.
final _cbrt = () {
  final table = Uint16List(65537);
  var r = 0;
  for (var v = 0; v <= 65536; v++) {
    final x = v << 20;
    while ((r + 1) * (r + 1) * (r + 1) <= x) {
      r++;
    }
    table[v] = r;
  }
  return table;
}();

/// Writes OKLab x4096 of an 8-bit pixel to [out] at [offset]; P3 shares sRGB's curve.
void okLab(
  int r,
  int g,
  int b,
  List<List<int>> toLms,
  Int32List out,
  int offset,
) {
  final lr = srgbToLinear[r];
  final lg = srgbToLinear[g];
  final lb = srgbToLinear[b];
  final [lRow, mRow, sRow] = toLms;
  final l = _cbrt[(lRow[0] * lr + lRow[1] * lg + lRow[2] * lb + 2048) >> 12];
  final m = _cbrt[(mRow[0] * lr + mRow[1] * lg + mRow[2] * lb + 2048) >> 12];
  final s = _cbrt[(sRow[0] * lr + sRow[1] * lg + sRow[2] * lb + 2048) >> 12];
  out[offset] = (862 * l + 3251 * m - 17 * s + 2048) >> 12;
  out[offset + 1] = (8102 * l - 9948 * m + 1846 * s + 2048) >> 12;
  out[offset + 2] = (106 * l + 3206 * m - 3312 * s + 2048) >> 12;
}
