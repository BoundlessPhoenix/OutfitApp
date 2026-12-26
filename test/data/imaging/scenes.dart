import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// 32-bit LCG (Numerical Recipes): unlike Random, stable across SDKs.
final class Lcg {
  Lcg(int seed) : _state = seed & 0xffffffff;

  int _state;

  int next() => _state = (_state * 1664525 + 1013904223) & 0xffffffff;

  /// Uniform in [0, n).
  int below(int n) => (next() * n) >> 32;

  /// Uniform in [-amplitude, amplitude].
  int jitter(int amplitude) => below(amplitude * 2 + 1) - amplitude;
}

final class Rgb {
  const Rgb(this.r, this.g, this.b);

  final int r;
  final int g;
  final int b;
}

/// A region in pixel units; [contains] tests a point given in 1/q pixels.
abstract interface class Shape {
  bool contains(int x, int y, int q);
}

/// Axis-aligned box from (left, top) to (right, bottom), optional corners.
final class Box implements Shape {
  const Box(this.left, this.top, this.right, this.bottom, {this.radius = 0});

  final int left;
  final int top;
  final int right;
  final int bottom;
  final int radius;

  @override
  bool contains(int x, int y, int q) {
    if (x < left * q || x >= right * q || y < top * q || y >= bottom * q) {
      return false;
    }
    if (radius == 0) return true;
    final rq = radius * q;
    final cx = x < (left + radius) * q
        ? (left + radius) * q
        : (x > (right - radius) * q ? (right - radius) * q : x);
    final cy = y < (top + radius) * q
        ? (top + radius) * q
        : (y > (bottom - radius) * q ? (bottom - radius) * q : y);
    final dx = x - cx;
    final dy = y - cy;
    return dx * dx + dy * dy <= rq * rq;
  }
}

final class Ellipse implements Shape {
  const Ellipse(this.cx, this.cy, this.rx, this.ry);

  final int cx;
  final int cy;
  final int rx;
  final int ry;

  @override
  bool contains(int x, int y, int q) {
    final dx = (x - cx * q) * ry;
    final dy = (y - cy * q) * rx;
    final r = rx * ry * q;
    return dx * dx + dy * dy <= r * r;
  }
}

/// Symmetric trapezoid around [cx], half-widths at its top and bottom.
final class Trapezoid implements Shape {
  const Trapezoid(
    this.cx,
    this.top,
    this.bottom,
    this.topHalf,
    this.bottomHalf,
  );

  final int cx;
  final int top;
  final int bottom;
  final int topHalf;
  final int bottomHalf;

  @override
  bool contains(int x, int y, int q) {
    if (y < top * q || y >= bottom * q) return false;
    final span = (bottom - top) * q;
    final half = topHalf * (bottom * q - y) + bottomHalf * (y - top * q);
    final dx = (x - cx * q).abs();
    return dx * span <= half * q;
  }
}

final class Union implements Shape {
  const Union(this.parts);

  final List<Shape> parts;

  @override
  bool contains(int x, int y, int q) => parts.any((s) => s.contains(x, y, q));
}

final class Minus implements Shape {
  const Minus(this.shape, this.hole);

  final Shape shape;
  final Shape hole;

  @override
  bool contains(int x, int y, int q) =>
      shape.contains(x, y, q) && !hole.contains(x, y, q);
}

/// Horizontal stripes: the top half of every [period] rows.
final class Stripes implements Shape {
  const Stripes(this.period);

  final int period;

  @override
  bool contains(int x, int y, int q) => (y ~/ q) % period < period ~/ 2;
}

/// A garment: its silhouette, colour and printed patches (still garment).
final class Piece {
  const Piece(this.shape, this.color, {this.prints = const []});

  final Shape shape;
  final Rgb color;
  final List<(Shape, Rgb)> prints;

  Rgb colorAt(int x, int y, int q) {
    for (final (shape, color) in prints) {
      if (shape.contains(x, y, q)) return color;
    }
    return color;
  }
}

/// The surface the garments lie on.
sealed class Floor {
  const Floor();

  Rgb at(int x, int y);
}

final class SolidFloor extends Floor {
  const SolidFloor(this.color);

  final Rgb color;

  @override
  Rgb at(int x, int y) => color;
}

/// [top] above row [splitY], [bottom] below: a wall meeting a floor.
final class SplitFloor extends Floor {
  const SplitFloor(this.top, this.bottom, this.splitY);

  final Rgb top;
  final Rgb bottom;
  final int splitY;

  @override
  Rgb at(int x, int y) => y < splitY ? top : bottom;
}

/// Square blocks of random colours: a cluttered background.
final class BlockFloor extends Floor {
  const BlockFloor(this.size, this.seed);

  final int size;
  final int seed;

  @override
  Rgb at(int x, int y) {
    final lcg = Lcg(seed + (x ~/ size) * 1000003 + (y ~/ size) * 7919)
      ..next()
      ..next();
    return Rgb(lcg.below(256), lcg.below(256), lcg.below(256));
  }
}

/// Folded plaid shirts piled edge to edge in staggered rows: no floor shows.
final class PlaidPile extends Floor {
  const PlaidPile(this.kinds, {this.shirtWidth = 240, this.shirtHeight = 180});

  /// Plaid index per shirt, row by row; odd rows shift half a shirt left.
  final List<List<int>> kinds;
  final int shirtWidth;
  final int shirtHeight;

  /// (base, band, crossing) colours of each plaid.
  static const plaids = <(Rgb, Rgb, Rgb)>[
    (Rgb(50, 58, 82), Rgb(120, 134, 160), Rgb(32, 36, 52)),
    (Rgb(60, 62, 74), Rgb(130, 132, 140), Rgb(38, 38, 46)),
    (Rgb(176, 34, 40), Rgb(52, 20, 24), Rgb(26, 12, 14)),
    (Rgb(204, 168, 60), Rgb(96, 84, 44), Rgb(54, 46, 30)),
    (Rgb(196, 194, 186), Rgb(112, 114, 124), Rgb(60, 60, 66)),
  ];

  @override
  Rgb at(int x, int y) {
    final row = y ~/ shirtHeight;
    final shifted = x + (row.isOdd ? shirtWidth ~/ 2 : 0);
    final col = shifted ~/ shirtWidth;
    final lx = shifted % shirtWidth;
    final ly = y % shirtHeight;
    if (lx < 5 || ly < 5) return const Rgb(24, 24, 28);
    final (base, band, crossing) = plaids[kinds[row][col]];
    final period = 22 + (row * 5 + col * 3) % 10;
    final vertical = (lx + col * 7) % period < period ~/ 4;
    final horizontal = (ly + row * 5) % period < period ~/ 4;
    if (vertical && horizontal) return crossing;
    return vertical || horizontal ? band : base;
  }
}

/// A soft elliptical shadow; [depth] darkens its centre by depth/256.
final class Shadow {
  const Shadow(this.cx, this.cy, this.rx, this.ry, this.depth);

  final int cx;
  final int cy;
  final int rx;
  final int ry;
  final int depth;

  int darkeningAt(int x, int y) {
    final dx = (2 * x + 1 - 2 * cx) * ry;
    final dy = (2 * y + 1 - 2 * cy) * rx;
    final den = 4 * rx * rx * ry * ry;
    final dist = dx * dx + dy * dy;
    return dist >= den ? 0 : depth * (den - dist) ~/ den;
  }
}

final class SceneSpec {
  const SceneSpec({
    required this.width,
    required this.height,
    required this.floor,
    this.pieces = const [],
    this.gradient = 0,
    this.noise = 0,
    this.shadow,
    this.castShadows = const [],
    this.seed = 1,
    this.supersample = 2,
    this.transparentFloor = false,
    this.soften = true,
  });

  final int width;
  final int height;
  final Floor floor;

  /// Later pieces lie on top of earlier ones.
  final List<Piece> pieces;

  /// Diagonal lighting change of up to ± this many levels.
  final int gradient;

  /// Per-channel sensor noise of up to ± this many levels.
  final int noise;
  final Shadow? shadow;

  /// Hard-edged shadows on the floor: shape and darkening in %.
  final List<(Shape, int)> castShadows;
  final int seed;
  final int supersample;

  /// Renders RGBA with the floor fully transparent (an already cut-out PNG).
  final bool transparentFloor;

  /// Blurs edges slightly, like a real lens.
  final bool soften;
}

final class Scene {
  const Scene(this.width, this.height, this.pixels, this.truth, this.channels);

  final int width;
  final int height;

  /// Interleaved RGB or RGBA bytes.
  final Uint8List pixels;

  /// 1 where a garment covers at least half of the pixel.
  final Uint8List truth;
  final int channels;

  img.Image toImage() => img.Image.fromBytes(
    width: width,
    height: height,
    bytes: Uint8List.fromList(pixels).buffer,
    numChannels: channels,
  );

  Uint8List png() => img.encodePng(toImage(), level: 1);

  Uint8List jpeg({int quality = 92}) =>
      img.encodeJpg(toImage(), quality: quality);
}

Scene renderScene(SceneSpec spec) {
  final w = spec.width;
  final h = spec.height;
  final ss = spec.supersample;
  final q = ss * 2;
  final samples = ss * ss;
  final channels = spec.transparentFloor ? 4 : 3;
  final pixels = Uint8List(w * h * channels);
  final truth = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final base = spec.floor.at(x, y);
      final light = spec.gradient * ((x + y) * 2 - (w + h)) ~/ (w + h);
      var shade = 256 - (spec.shadow?.darkeningAt(x, y) ?? 0);
      for (final (shape, depth) in spec.castShadows) {
        if (shape.contains(x * q + ss, y * q + ss, q)) {
          shade = shade * (100 - depth) ~/ 100;
        }
      }
      final floor = [
        _byte(((base.r + light) * shade) >> 8),
        _byte(((base.g + light) * shade) >> 8),
        _byte(((base.b + light) * shade) >> 8),
      ];
      final sum = [0, 0, 0];
      var covered = 0;
      for (var sy = 0; sy < ss; sy++) {
        for (var sx = 0; sx < ss; sx++) {
          final px = x * q + sx * 2 + 1;
          final py = y * q + sy * 2 + 1;
          Rgb? hit;
          for (var k = spec.pieces.length - 1; k >= 0; k--) {
            final piece = spec.pieces[k];
            if (piece.shape.contains(px, py, q)) {
              hit = piece.colorAt(px, py, q);
              break;
            }
          }
          if (hit == null) {
            if (!spec.transparentFloor) {
              for (var c = 0; c < 3; c++) {
                sum[c] += floor[c];
              }
            }
            continue;
          }
          covered++;
          sum[0] += _byte(hit.r + light);
          sum[1] += _byte(hit.g + light);
          sum[2] += _byte(hit.b + light);
        }
      }
      final i = y * w + x;
      if (covered * 2 >= samples) truth[i] = 1;
      final p = i * channels;
      if (spec.transparentFloor) {
        if (covered == 0) continue;
        for (var c = 0; c < 3; c++) {
          pixels[p + c] = (sum[c] + covered ~/ 2) ~/ covered;
        }
        pixels[p + 3] = (covered * 255 + samples ~/ 2) ~/ samples;
      } else {
        for (var c = 0; c < 3; c++) {
          pixels[p + c] = (sum[c] + samples ~/ 2) ~/ samples;
        }
      }
    }
  }
  final soft = spec.soften && !spec.transparentFloor
      ? _boxBlur(pixels, w, h)
      : pixels;
  if (spec.noise > 0) {
    final lcg = Lcg(spec.seed);
    for (var i = 0; i < w * h; i++) {
      final p = i * channels;
      if (channels == 4 && soft[p + 3] == 0) continue;
      for (var c = 0; c < 3; c++) {
        soft[p + c] = _byte(soft[p + c] + lcg.jitter(spec.noise));
      }
    }
  }
  return Scene(w, h, soft, truth, channels);
}

// 3x3 box blur of RGB, like a slightly soft lens.
Uint8List _boxBlur(Uint8List rgb, int w, int h) {
  final out = Uint8List(rgb.length);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      for (var c = 0; c < 3; c++) {
        var sum = 0;
        for (var dy = -1; dy <= 1; dy++) {
          final yy = (y + dy).clamp(0, h - 1);
          for (var dx = -1; dx <= 1; dx++) {
            final xx = (x + dx).clamp(0, w - 1);
            sum += rgb[(yy * w + xx) * 3 + c];
          }
        }
        out[(y * w + x) * 3 + c] = (sum + 4) ~/ 9;
      }
    }
  }
  return out;
}

int _byte(int v) => v < 0 ? 0 : (v > 255 ? 255 : v);

// Colours.
const darkFloor = Rgb(42, 40, 38);
const lightSheet = Rgb(236, 233, 228);
const greenFloor = Rgb(52, 128, 70);
const white = Rgb(242, 241, 236);
const navy = Rgb(30, 42, 84);
const red = Rgb(196, 34, 44);
const tan = Rgb(196, 160, 112);
const grey = Rgb(128, 128, 128);
const nearGrey = Rgb(140, 140, 140);
const black = Rgb(22, 22, 24);
const charcoal = Rgb(70, 70, 72);
const beige = Rgb(230, 215, 190);
const cream = Rgb(240, 234, 220);
const olive = Rgb(90, 90, 50);
const darkBrown = Rgb(70, 50, 35);

/// A T-shirt silhouette centred at ([cx], [cy]) about [size] pixels tall.
Shape tee(int cx, int cy, int size) {
  final half = size * 36 ~/ 100;
  final top = cy - size ~/ 2;
  final bottom = cy + size ~/ 2;
  return Union([
    Box(cx - half, top, cx + half, bottom, radius: size ~/ 20),
    Box(
      cx - half - size * 22 ~/ 100,
      top,
      cx + half + size * 22 ~/ 100,
      top + size * 28 ~/ 100,
      radius: size ~/ 25,
    ),
  ]);
}

/// Trousers centred on [cx] from [top] to [bottom].
Shape trousers(int cx, int top, int bottom, int width) {
  final half = width ~/ 2;
  final waist = (bottom - top) ~/ 6;
  return Union([
    Box(cx - half, top, cx + half, top + waist),
    Box(cx - half, top, cx - width ~/ 12, bottom),
    Box(cx + width ~/ 12, top, cx + half, bottom),
  ]);
}

/// A dress: a bodice box over a flared skirt.
Shape dress(int cx, int top, int bottom, int width) {
  final bodice = (bottom - top) * 35 ~/ 100;
  return Union([
    Box(
      cx - width * 30 ~/ 100,
      top,
      cx + width * 30 ~/ 100,
      top + bodice,
      radius: width ~/ 16,
    ),
    Trapezoid(cx, top + bodice - 2, bottom, width * 28 ~/ 100, width ~/ 2),
  ]);
}

/// White tee on a dark floor; [share] is its height in % of the frame.
SceneSpec whiteOnDark({int width = 960, int height = 720, int share = 60}) =>
    SceneSpec(
      width: width,
      height: height,
      floor: const SolidFloor(darkFloor),
      noise: 6,
      pieces: [
        Piece(tee(width ~/ 2, height ~/ 2, height * share ~/ 100), white),
      ],
    );

/// Navy tee on a light sheet, sized like a small web product photo.
SceneSpec navyTee({required int width, required int height}) => SceneSpec(
  width: width,
  height: height,
  floor: const SolidFloor(lightSheet),
  noise: 6,
  seed: 3,
  pieces: [Piece(tee(width ~/ 2, height ~/ 2, height * 60 ~/ 100), navy)],
);

SceneSpec navyOnLight() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(lightSheet),
  noise: 6,
  seed: 2,
  pieces: [Piece(trousers(470, 120, 640, 300), navy)],
);

SceneSpec redOnGreen() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(greenFloor),
  noise: 6,
  seed: 3,
  pieces: [Piece(dress(490, 90, 640, 380), red)],
);

/// Navy tee on a light sheet with a lighting gradient, noise and a shadow.
SceneSpec harshLight() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(lightSheet),
  gradient: 20,
  noise: 8,
  seed: 4,
  shadow: const Shadow(510, 400, 300, 270, 46),
  pieces: [Piece(tee(480, 360, 430), navy)],
);

/// Navy trousers with the photographer's 30% shadow over the bottom edge.
SceneSpec photographerShadow() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(lightSheet),
  noise: 6,
  seed: 2,
  castShadows: const [(Ellipse(480, 760, 320, 200), 30)],
  pieces: [Piece(trousers(470, 120, 640, 300), navy)],
);

/// Navy trousers beside a hard 40% lamp shadow that touches them.
SceneSpec lampShadow() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(lightSheet),
  noise: 6,
  seed: 2,
  castShadows: const [(Box(470, 140, 820, 660), 40)],
  pieces: [Piece(trousers(470, 120, 640, 300), navy)],
);

/// Neutral dark pieces on a light sheet, which look like deep shadows.
SceneSpec blackOnLight() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(lightSheet),
  noise: 6,
  seed: 16,
  castShadows: const [(Ellipse(480, 760, 320, 200), 30)],
  pieces: [Piece(tee(480, 340, 400), black)],
);

SceneSpec charcoalOnLight() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(lightSheet),
  noise: 6,
  seed: 17,
  castShadows: const [(Ellipse(480, 760, 320, 200), 30)],
  pieces: [Piece(tee(480, 340, 400), charcoal)],
);

/// Dark, muted pieces on warm floors, whose edge blends look like shadow.
SceneSpec oliveOnBeige() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(beige),
  noise: 6,
  seed: 24,
  pieces: [Piece(trousers(470, 120, 640, 300), olive)],
);

SceneSpec darkBrownOnCream() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(cream),
  noise: 6,
  seed: 25,
  pieces: [Piece(trousers(470, 120, 640, 300), darkBrown)],
);

SceneSpec oliveBesideShadow() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(beige),
  noise: 6,
  seed: 26,
  castShadows: const [(Box(470, 140, 820, 660), 40)],
  pieces: [Piece(trousers(470, 120, 640, 300), olive)],
);

SceneSpec shoePair() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(lightSheet),
  noise: 6,
  seed: 5,
  pieces: [
    Piece(const Box(300, 240, 420, 520, radius: 50), navy),
    Piece(const Box(540, 230, 660, 510, radius: 50), navy),
  ],
);

/// A bag whose handle loop encloses floor (about 2% of the frame).
SceneSpec bagWithHandle() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(darkFloor),
  noise: 6,
  seed: 6,
  pieces: [
    Piece(
      Union([
        const Minus(Ellipse(480, 330, 150, 140), Ellipse(480, 330, 110, 100)),
        const Box(300, 330, 660, 600, radius: 30),
      ]),
      tan,
    ),
  ],
);

/// White dress with a small dark print (about 0.1% of the frame).
SceneSpec printedDress() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(darkFloor),
  noise: 6,
  seed: 7,
  pieces: [
    Piece(
      dress(480, 80, 650, 400),
      white,
      prints: [(const Ellipse(480, 420, 16, 14), darkFloor)],
    ),
  ],
);

/// Red tee with white stripes on a dark floor: a patterned piece.
SceneSpec stripedTee() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(darkFloor),
  noise: 6,
  seed: 28,
  pieces: [
    Piece(tee(480, 360, 430), red, prints: [(const Stripes(24), white)]),
  ],
);

/// Graphic tees whose logo is close to the floor colour.
SceneSpec blackLogoTee() =>
    _logoTee(darkFloor, white, const Rgb(18, 18, 18), _logo, 18);
SceneSpec charcoalLogoTee() =>
    _logoTee(darkFloor, white, const Rgb(55, 52, 50), _logo, 19);
SceneSpec whiteLogoTee() =>
    _logoTee(lightSheet, navy, const Rgb(245, 245, 245), _logo, 20);

/// A logo of about 0.6% of the frame.
SceneSpec smallLogoTee() => _logoTee(
  darkFloor,
  white,
  const Rgb(18, 18, 18),
  const Box(440, 330, 520, 380),
  21,
);

const _logo = Box(400, 300, 560, 420);

SceneSpec _logoTee(Rgb floor, Rgb garment, Rgb ink, Shape logo, int seed) =>
    SceneSpec(
      width: 960,
      height: 720,
      floor: SolidFloor(floor),
      noise: 6,
      seed: seed,
      pieces: [
        Piece(tee(480, 360, 430), garment, prints: [(logo, ink)]),
      ],
    );

/// A sock-sized piece, about 1% of the frame.
SceneSpec smallPiece() => const SceneSpec(
  width: 960,
  height: 720,
  floor: SolidFloor(darkFloor),
  noise: 6,
  seed: 22,
  pieces: [Piece(Ellipse(480, 360, 60, 40), white)],
);

SceneSpec touchingBottom() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(lightSheet),
  noise: 6,
  seed: 8,
  pieces: [Piece(trousers(480, 260, 720, 280), navy)],
);

SceneSpec greyOnGrey() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SolidFloor(nearGrey),
  noise: 6,
  seed: 9,
  pieces: [Piece(tee(480, 360, 430), grey)],
);

SceneSpec emptyFloor() => const SceneSpec(
  width: 960,
  height: 720,
  floor: SolidFloor(darkFloor),
  noise: 8,
  gradient: 6,
  seed: 10,
);

SceneSpec noisyEmptySheet() => const SceneSpec(
  width: 960,
  height: 720,
  floor: SolidFloor(lightSheet),
  noise: 16,
  gradient: 10,
  seed: 23,
);

SceneSpec fillsFrame() => const SceneSpec(
  width: 960,
  height: 720,
  floor: SolidFloor(darkFloor),
  noise: 6,
  seed: 11,
  pieces: [Piece(Box(28, 22, 932, 698), white)],
);

SceneSpec clutteredFloor() => SceneSpec(
  width: 960,
  height: 720,
  floor: const BlockFloor(48, 12),
  seed: 12,
  pieces: [Piece(tee(480, 360, 400), white)],
);

/// A frame full of plaid shirts running off every edge, many colours.
SceneSpec plaidPile() => const SceneSpec(
  width: 960,
  height: 720,
  floor: PlaidPile([
    [0, 1, 4, 0],
    [1, 0, 2, 0, 3],
    [0, 2, 1, 4],
    [3, 0, 1, 0, 2],
  ]),
  noise: 6,
  seed: 27,
);

/// Wall above, floor below: the background has two colours.
SceneSpec wallAndFloor() => SceneSpec(
  width: 960,
  height: 720,
  floor: const SplitFloor(lightSheet, Rgb(92, 70, 52), 300),
  noise: 6,
  seed: 13,
  pieces: [Piece(tee(480, 380, 400), red)],
);

SceneSpec precutPiece() => SceneSpec(
  width: 800,
  height: 600,
  floor: const SolidFloor(darkFloor),
  seed: 14,
  transparentFloor: true,
  pieces: [Piece(tee(400, 300, 360), red)],
);
