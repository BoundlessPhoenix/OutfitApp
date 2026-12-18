import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:outfit_app/data/imaging/background_model.dart';
import 'package:outfit_app/data/imaging/color_distance.dart';
import 'package:outfit_app/data/imaging/cutout_params.dart';
import 'package:outfit_app/data/imaging/mask_builder.dart';

/// A pixel rectangle in source coordinates.
final class CropRect {
  const CropRect(this.left, this.top, this.width, this.height);

  final int left;
  final int top;
  final int width;
  final int height;

  @override
  bool operator ==(Object other) =>
      other is CropRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() => 'CropRect($left, $top, $width, $height)';
}

/// [width]x[height] scaled down to fit [longEdge], aspect kept.
(int, int) fitLongEdge(int width, int height, int longEdge) {
  if (width <= longEdge && height <= longEdge) return (width, height);
  if (width >= height) {
    return (longEdge, math.max(1, (height * longEdge + width ~/ 2) ~/ width));
  }
  return (math.max(1, (width * longEdge + height ~/ 2) ~/ height), longEdge);
}

/// The mask's foreground box in source pixels plus margin; null when empty.
CropRect? cropAroundMask(
  Uint8List mask,
  int maskWidth,
  int maskHeight,
  int sourceWidth,
  int sourceHeight,
  CutoutParams params,
) {
  var x0 = maskWidth;
  var y0 = maskHeight;
  var x1 = -1;
  var y1 = -1;
  for (var y = 0; y < maskHeight; y++) {
    final row = y * maskWidth;
    for (var x = 0; x < maskWidth; x++) {
      if (mask[row + x] == 0) continue;
      if (x < x0) x0 = x;
      if (x > x1) x1 = x;
      if (y < y0) y0 = y;
      y1 = y;
    }
  }
  if (x1 < 0) return null;
  final margin = math.max(
    params.minCropMargin,
    math.max(sourceWidth, sourceHeight) * params.cropMarginBp ~/ 10000,
  );
  final left = math.max(0, x0 * sourceWidth ~/ maskWidth - margin);
  final top = math.max(0, y0 * sourceHeight ~/ maskHeight - margin);
  final right = math.min(
    sourceWidth,
    _ceilDiv((x1 + 1) * sourceWidth, maskWidth) + margin,
  );
  final bottom = math.min(
    sourceHeight,
    _ceilDiv((y1 + 1) * sourceHeight, maskHeight) + margin,
  );
  return CropRect(left, top, right - left, bottom - top);
}

/// Crop alpha: the upsampled coarse mask, re-derived from colour near edges.
Uint8List refineAlpha({
  required Uint8List rgb,
  required int width,
  required int height,
  required Uint8List mask,
  required int maskWidth,
  required int maskHeight,
  required CropRect crop,
  required int sourceWidth,
  required int sourceHeight,
  required List<BackgroundColor> background,
  required int threshold,
  required CutoutParams params,
}) {
  final (xi, xf) = _axisMap(
    width,
    crop.left,
    crop.width,
    sourceWidth,
    maskWidth,
  );
  final (yi, yf) = _axisMap(
    height,
    crop.top,
    crop.height,
    sourceHeight,
    maskHeight,
  );
  final n = width * height;
  final coarse = Uint8List(n);
  for (var y = 0; y < height; y++) {
    final r0 = yi[y] * maskWidth;
    final r1 = math.min(yi[y] + 1, maskHeight - 1) * maskWidth;
    final fy = yf[y];
    for (var x = 0; x < width; x++) {
      final c0 = xi[x];
      final c1 = math.min(c0 + 1, maskWidth - 1);
      final fx = xf[x];
      final top = mask[r0 + c0] * (256 - fx) + mask[r0 + c1] * fx;
      final bottom = mask[r1 + c0] * (256 - fx) + mask[r1 + c1] * fx;
      // Snaps the bilinear blend of the 0/1 mask at one half.
      coarse[y * width + x] = top * (256 - fy) + bottom * fy >= 32768 ? 1 : 0;
    }
  }

  final boundary = Uint8List(n);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = y * width + x;
      if (x + 1 < width && coarse[i] != coarse[i + 1]) {
        boundary[i] = 1;
        boundary[i + 1] = 1;
      }
      if (y + 1 < height && coarse[i] != coarse[i + width]) {
        boundary[i] = 1;
        boundary[i + width] = 1;
      }
    }
  }
  final scale = math.max(
    _ceilDiv(width * sourceWidth, crop.width * maskWidth),
    _ceilDiv(height * sourceHeight, crop.height * maskHeight),
  );
  final band = dilateMask(boundary, width, height, params.edgeBand + scale);

  final soft = math.max(params.minEdgeSoftness, threshold ~/ 4);
  final ycc = rgbToYcc(rgb);
  final mean = _boxMean(ycc, width, height);
  final low = _noiseFloor(ycc, mean, coarse, band, soft, threshold);
  final garment = _spreadSeedColor(mean, coarse, band, width, height, 1);
  final floor = _spreadSeedColor(mean, coarse, band, width, height, 0);
  final alpha = Uint8List(n);
  for (var i = 0, p = 0; i < n; i++, p += 3) {
    if (band[i] == 0) {
      alpha[i] = coarse[i] * 255;
      continue;
    }
    // Plain distance to the nearest floor colour, the local (shadowed) one too.
    final y = ycc[p];
    final cb = ycc[p + 1];
    final cr = ycc[p + 2];
    var d = 256;
    var by = 0;
    var bcb = 0;
    var bcr = 0;
    for (final c in background) {
      final v = colorDistance(y, cb, cr, c.y, c.cb, c.cr);
      if (v < d) {
        d = v;
        by = c.y;
        bcb = c.cb;
        bcr = c.cr;
      }
    }
    if (floor[p] >= 0) {
      final v = colorDistance(y, cb, cr, floor[p], floor[p + 1], floor[p + 2]);
      if (v < d) {
        d = v;
        by = floor[p];
        bcb = floor[p + 1];
        bcr = floor[p + 2];
      }
    }
    // Ramp from the floor's noise to the nearest solid garment colour.
    final reference = garment[p] < 0
        ? 0
        : colorDistance(
            garment[p],
            garment[p + 1],
            garment[p + 2],
            by,
            bcb,
            bcr,
          );
    final high = reference == 0
        ? threshold + soft
        : math.max(low + soft, reference);
    alpha[i] = d <= low
        ? 0
        : d >= high
        ? 255
        : ((d - low) * 255 + (high - low) ~/ 2) ~/ (high - low);
  }
  return alpha;
}

// 99th percentile of the sure floor's noise, kept within the ramp.
int _noiseFloor(
  Uint8List ycc,
  Uint8List mean,
  Uint8List coarse,
  Uint8List band,
  int soft,
  int threshold,
) {
  final histogram = Int32List(256);
  var count = 0;
  for (var i = 0, p = 0; i < coarse.length; i++, p += 3) {
    if (coarse[i] == 1 || band[i] == 1) continue;
    histogram[colorDistance(
      ycc[p],
      ycc[p + 1],
      ycc[p + 2],
      mean[p],
      mean[p + 1],
      mean[p + 2],
    )]++;
    count++;
  }
  if (count == 0) return threshold - soft;
  var cumulative = 0;
  var v = 0;
  for (; v < 255; v++) {
    cumulative += histogram[v];
    if (cumulative * 100 >= count * 99) break;
  }
  return v < soft ? soft : (v > threshold - soft ? threshold - soft : v);
}

// 3x3 mean of interleaved Y'CbCr, edges replicated, rounded to nearest.
Uint8List _boxMean(Uint8List ycc, int width, int height) {
  final rows = Uint16List(ycc.length);
  final stride = width * 3;
  for (var y = 0; y < height; y++) {
    final row = y * stride;
    for (var x = 0; x < width; x++) {
      final l = row + (x > 0 ? x - 1 : 0) * 3;
      final c = row + x * 3;
      final r = row + (x < width - 1 ? x + 1 : x) * 3;
      for (var k = 0; k < 3; k++) {
        rows[c + k] = ycc[l + k] + ycc[c + k] + ycc[r + k];
      }
    }
  }
  final out = Uint8List(ycc.length);
  for (var y = 0; y < height; y++) {
    final up = (y > 0 ? y - 1 : 0) * stride;
    final here = y * stride;
    final down = (y < height - 1 ? y + 1 : y) * stride;
    for (var i = 0; i < stride; i++) {
      out[here + i] = (rows[up + i] + rows[here + i] + rows[down + i] + 4) ~/ 9;
    }
  }
  return out;
}

// Per band pixel, the 3x3 mean of the nearest sure [side] pixel, or -1s.
Int16List _spreadSeedColor(
  Uint8List mean,
  Uint8List coarse,
  Uint8List band,
  int width,
  int height,
  int side,
) {
  final n = coarse.length;
  final color = Int16List(n * 3)..fillRange(0, n * 3, -1);
  final queue = Int32List(n);
  var tail = 0;
  for (var i = 0; i < n; i++) {
    if (coarse[i] != side || band[i] == 1) continue;
    final x = i % width;
    if ((x > 0 && band[i - 1] == 1) ||
        (x < width - 1 && band[i + 1] == 1) ||
        (i >= width && band[i - width] == 1) ||
        (i + width < n && band[i + width] == 1)) {
      for (var k = 0; k < 3; k++) {
        color[i * 3 + k] = mean[i * 3 + k];
      }
      queue[tail++] = i;
    }
  }
  void spread(int from, int to) {
    if (band[to] == 0 || color[to * 3] >= 0) return;
    for (var k = 0; k < 3; k++) {
      color[to * 3 + k] = color[from * 3 + k];
    }
    queue[tail++] = to;
  }

  for (var head = 0; head < tail; head++) {
    final i = queue[head];
    final x = i % width;
    if (x > 0) spread(i, i - 1);
    if (x < width - 1) spread(i, i + 1);
    if (i >= width) spread(i, i - width);
    if (i + width < n) spread(i, i + width);
  }
  return color;
}

/// RGBA with the background colour removed from partly transparent pixels.
Uint8List unmixToRgba(
  Uint8List rgb,
  Uint8List alpha,
  List<BackgroundColor> background,
) {
  final n = alpha.length;
  final out = Uint8List(n * 4);
  for (var i = 0, s = 0, d = 0; i < n; i++, s += 3, d += 4) {
    final a = alpha[i];
    if (a == 0) continue;
    var r = rgb[s];
    var g = rgb[s + 1];
    var b = rgb[s + 2];
    if (a < 255 && background.isNotEmpty) {
      final bg = _nearestColor(background, r, g, b);
      r = _unmix(r, bg.r, a);
      g = _unmix(g, bg.g, a);
      b = _unmix(b, bg.b, a);
    }
    out[d] = r;
    out[d + 1] = g;
    out[d + 2] = b;
    out[d + 3] = a;
  }
  return out;
}

Uint8List premultiply(Uint8List rgba) {
  final out = Uint8List(rgba.length);
  for (var p = 0; p < rgba.length; p += 4) {
    final a = rgba[p + 3];
    out[p] = (rgba[p] * a + 127) ~/ 255;
    out[p + 1] = (rgba[p + 1] * a + 127) ~/ 255;
    out[p + 2] = (rgba[p + 2] * a + 127) ~/ 255;
    out[p + 3] = a;
  }
  return out;
}

Uint8List unpremultiply(Uint8List rgba) {
  final out = Uint8List(rgba.length);
  for (var p = 0; p < rgba.length; p += 4) {
    final a = rgba[p + 3];
    if (a == 0) continue;
    final half = a ~/ 2;
    out[p] = math.min(255, (rgba[p] * 255 + half) ~/ a);
    out[p + 1] = math.min(255, (rgba[p + 1] * 255 + half) ~/ a);
    out[p + 2] = math.min(255, (rgba[p + 2] * 255 + half) ~/ a);
    out[p + 3] = a;
  }
  return out;
}

/// Box-average resize of an RGBA image in premultiplied space (no fringes).
img.Image resizeRgba(img.Image rgba, int width, int height) {
  final bytes = premultiply(rgba.getBytes(order: img.ChannelOrder.rgba));
  final resized = img.copyResize(
    img.Image.fromBytes(
      width: rgba.width,
      height: rgba.height,
      bytes: bytes.buffer,
      numChannels: 4,
    ),
    width: width,
    height: height,
    interpolation: img.Interpolation.average,
  );
  return img.Image.fromBytes(
    width: width,
    height: height,
    bytes: unpremultiply(resized.getBytes(order: img.ChannelOrder.rgba)).buffer,
    numChannels: 4,
  )..iccProfile = rgba.iccProfile;
}

// Mask index and 1/256 fraction at each output pixel centre, in fixed point.
(Int32List, Uint8List) _axisMap(
  int outLength,
  int cropStart,
  int cropLength,
  int sourceLength,
  int maskLength,
) {
  final index = Int32List(outLength);
  final fraction = Uint8List(outLength);
  final den = 2 * outLength * sourceLength;
  for (var c = 0; c < outLength; c++) {
    final pos =
        (2 * cropStart * outLength + (2 * c + 1) * cropLength) * maskLength -
        outLength * sourceLength;
    var i0 = pos >= 0 ? pos ~/ den : -((-pos + den - 1) ~/ den);
    var f = (pos - i0 * den) * 256 ~/ den;
    if (i0 < 0) {
      i0 = 0;
      f = 0;
    } else if (i0 >= maskLength - 1) {
      i0 = maskLength - 1;
      f = 0;
    }
    index[c] = i0;
    fraction[c] = f;
  }
  return (index, fraction);
}

BackgroundColor _nearestColor(
  List<BackgroundColor> background,
  int r,
  int g,
  int b,
) {
  final y = lumaOf(r, g, b);
  final cb = cbOf(r, g, b);
  final cr = crOf(r, g, b);
  var best = background.first;
  var bestDistance = best.distanceTo(y, cb, cr);
  for (var k = 1; k < background.length; k++) {
    final d = background[k].distanceTo(y, cb, cr);
    if (d < bestDistance) {
      best = background[k];
      bestDistance = d;
    }
  }
  return best;
}

int _unmix(int c, int b, int a) {
  final v = (c * 255 - (255 - a) * b + a ~/ 2) ~/ a;
  return v < 0 ? 0 : (v > 255 ? 255 : v);
}

int _ceilDiv(int a, int b) => (a + b - 1) ~/ b;
