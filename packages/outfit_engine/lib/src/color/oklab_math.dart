/// Floor square root of [v] >= 0.
int isqrt(int v) {
  if (v < 2) return v;
  var x = v;
  var y = (x + 1) >> 1;
  while (y < x) {
    x = y;
    y = (x + v ~/ x) >> 1;
  }
  return x;
}

// atan(2^-i) in hundredths of a degree.
const _atan = [4500, 2657, 1404, 713, 358, 179, 90, 45, 22, 11, 6, 3, 1, 1];

/// Hue of (a, b) in hundredths of a degree, 0 to 35999 (integer CORDIC).
int hue100(int a, int b) {
  if (a == 0 && b == 0) return 0;
  var x = a << 10;
  var y = b << 10;
  var angle = 0;
  if (x < 0) {
    x = -x;
    y = -y;
    angle = 18000;
  }
  for (var i = 0; i < _atan.length; i++) {
    final dx = y >> i;
    final dy = x >> i;
    if (y > 0) {
      x += dx;
      y -= dy;
      angle += _atan[i];
    } else {
      x -= dx;
      y += dy;
      angle -= _atan[i];
    }
  }
  return angle % 36000;
}
