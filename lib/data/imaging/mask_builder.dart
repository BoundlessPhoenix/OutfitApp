import 'dart:typed_data';

import 'package:outfit_app/data/imaging/background_model.dart';
import 'package:outfit_app/data/imaging/cutout_params.dart';
import 'package:outfit_app/data/imaging/cutout_status.dart';

/// The coarse foreground mask (1 = item) and the numbers behind it.
final class MaskResult {
  const MaskResult({
    required this.status,
    required this.mask,
    required this.threshold,
    required this.separabilityBp,
    required this.coverageBp,
    required this.borderForegroundBp,
    this.components = 0,
    this.touchedSides = 0,
  });

  final CutoutStatus status;
  final Uint8List mask;
  final int threshold;
  final int separabilityBp;
  final int coverageBp;
  final int borderForegroundBp;

  /// Separate parts of the mask after clean-up.
  final int components;

  /// Image sides the mask runs into (0 to 4).
  final int touchedSides;
}

/// Otsu's threshold on a 256-bin histogram; 0 when no split exists.
final class OtsuResult {
  const OtsuResult(this.threshold, this.separabilityBp);

  final int threshold;
  final int separabilityBp;
}

/// Builds the coarse mask of a [width]x[height] Y'CbCr working image.
MaskResult buildMask(
  Uint8List ycc,
  int width,
  int height,
  List<BackgroundColor> background,
  CutoutParams params,
) {
  final n = width * height;
  final distance = distanceMap(ycc, background);
  final histogram = Int32List(256);
  for (var i = 0; i < n; i++) {
    histogram[distance[i]]++;
  }

  MaskResult fail(CutoutStatus status, {int threshold = 0, int eta = 0}) =>
      MaskResult(
        status: status,
        mask: Uint8List(n),
        threshold: threshold,
        separabilityBp: eta,
        coverageBp: 0,
        borderForegroundBp: 0,
      );

  // Plain distance here, so a faint darker piece is lowContrast, not noItem.
  var distinct = 0;
  for (var p = 0; p < ycc.length; p += 3) {
    if (_plainDistance(ycc, p, background) >= params.minThreshold) distinct++;
  }
  if (distinct * 10000 < params.minCoverageBp * n) {
    return fail(CutoutStatus.noItem);
  }

  final otsu = otsuThreshold(histogram);
  if (otsu.threshold < params.minThreshold ||
      otsu.separabilityBp < params.minSeparabilityBp) {
    return fail(
      CutoutStatus.lowContrast,
      threshold: otsu.threshold,
      eta: otsu.separabilityBp,
    );
  }
  final threshold = otsu.threshold > params.maxThreshold
      ? params.maxThreshold
      : otsu.threshold;

  final holeArea = (params.holeAreaBp * n + 9999) ~/ 10000;
  var mask = floodBackground(distance, width, height, threshold);
  reclaimHoles(
    mask,
    distance,
    width,
    height,
    threshold,
    holeArea,
    floorNoise(mask, distance, params.holeNoiseMargin),
  );
  mask = openMask(mask, width, height, params.openRadius);
  mask = closeMask(mask, width, height, params.closeRadius);
  final components = keepLargeComponents(
    mask,
    width,
    height,
    params.keepComponentBp,
    (params.minComponentBp * n + 9999) ~/ 10000,
  );
  fillSmallHoles(mask, width, height, holeArea);

  var covered = 0;
  for (var i = 0; i < n; i++) {
    covered += mask[i];
  }
  // Foreground on the top, right, bottom and left rows; corners count twice.
  var top = 0;
  var bottom = 0;
  var left = 0;
  var right = 0;
  for (var x = 0; x < width; x++) {
    top += mask[x];
    bottom += mask[(height - 1) * width + x];
  }
  for (var y = 0; y < height; y++) {
    left += mask[y * width];
    right += mask[y * width + width - 1];
  }
  final corners =
      mask[0] + mask[width - 1] + mask[(height - 1) * width] + mask[n - 1];
  final borderTotal = width * 2 + height * 2 - 4;
  final borderCovered = top + bottom + left + right - corners;
  var touchedSides = 0;
  for (final (count, length) in [
    (top, width),
    (right, height),
    (bottom, width),
    (left, height),
  ]) {
    if (count * 10000 >= params.sideTouchBp * length && count > 0) {
      touchedSides++;
    }
  }
  final coverageBp = covered * 10000 ~/ n;
  final borderBp = borderCovered * 10000 ~/ borderTotal;

  final CutoutStatus status;
  if (coverageBp < params.minCoverageBp) {
    status = CutoutStatus.noItem;
  } else if (coverageBp > params.maxCoverageBp) {
    status = CutoutStatus.fillsFrame;
  } else if (components > params.maxComponents) {
    status = CutoutStatus.clutteredBackground;
  } else if (borderBp > params.maxBorderForegroundBp ||
      touchedSides > params.maxTouchedSides) {
    status = CutoutStatus.cutOff;
  } else {
    status = CutoutStatus.ok;
  }
  return MaskResult(
    status: status,
    mask: mask,
    threshold: threshold,
    separabilityBp: otsu.separabilityBp,
    coverageBp: coverageBp,
    borderForegroundBp: borderBp,
    components: components,
    touchedSides: touchedSides,
  );
}

/// Per pixel, the distance to the nearest background colour.
Uint8List distanceMap(Uint8List ycc, List<BackgroundColor> background) {
  final n = ycc.length ~/ 3;
  final out = Uint8List(n);
  for (var i = 0, p = 0; i < n; i++, p += 3) {
    var best = 255;
    for (final c in background) {
      final d = c.distanceTo(ycc[p], ycc[p + 1], ycc[p + 2]);
      if (d < best) best = d;
    }
    out[i] = best;
  }
  return out;
}

int _plainDistance(Uint8List ycc, int p, List<BackgroundColor> background) {
  var best = 255;
  for (final c in background) {
    final d = c.plainDistanceTo(ycc[p], ycc[p + 1], ycc[p + 2]);
    if (d < best) best = d;
  }
  return best;
}

/// Twice the flooded floor's median distance plus [margin]; ignores shadows.
int floorNoise(Uint8List mask, Uint8List distance, int margin) {
  final histogram = Int32List(256);
  var count = 0;
  for (var i = 0; i < mask.length; i++) {
    if (mask[i] == 1) continue;
    histogram[distance[i]]++;
    count++;
  }
  return count == 0 ? margin : 2 * _percentile(histogram, count, 50) + margin;
}

// Lowest value whose cumulative count reaches [percent] of [count].
int _percentile(Int32List histogram, int count, int percent) {
  var cumulative = 0;
  for (var v = 0; v < 256; v++) {
    cumulative += histogram[v];
    if (cumulative * 100 >= count * percent) return v;
  }
  return 255;
}

/// Exact integer Otsu; a run of equal maxima (empty bins) picks its middle.
OtsuResult otsuThreshold(Int32List histogram) {
  var total = 0;
  var sum = 0;
  var squares = 0;
  for (var v = 0; v < 256; v++) {
    total += histogram[v];
    sum += v * histogram[v];
    squares += v * v * histogram[v];
  }
  final variance = squares * total - sum * sum;
  if (total == 0 || variance == 0) return const OtsuResult(0, 0);

  // Between-class variance at t is x² / (n0·n1) scaled by 1/total².
  var best = BigInt.zero;
  var bestN0 = 1;
  var bestN1 = 1;
  var first = 0;
  var last = 0;
  var n0 = 0;
  var sum0 = 0;
  for (var t = 1; t < 256; t++) {
    n0 += histogram[t - 1];
    sum0 += (t - 1) * histogram[t - 1];
    final n1 = total - n0;
    if (n0 == 0 || n1 == 0) continue;
    final x = BigInt.from(sum * n0 - sum0 * total);
    final score = x * x;
    final lhs = score * BigInt.from(bestN0) * BigInt.from(bestN1);
    final rhs = best * BigInt.from(n0) * BigInt.from(n1);
    if (first == 0 || lhs > rhs) {
      best = score;
      bestN0 = n0;
      bestN1 = n1;
      first = t;
      last = t;
    } else if (lhs == rhs && last == t - 1) {
      last = t;
    }
  }
  if (first == 0) return const OtsuResult(0, 0);
  final eta =
      best *
      BigInt.from(10000) ~/
      (BigInt.from(bestN0) * BigInt.from(bestN1) * BigInt.from(variance));
  return OtsuResult((first + last) ~/ 2, eta.toInt());
}

/// Floods from the border below [threshold]; unreached pixels are 1.
Uint8List floodBackground(
  Uint8List distance,
  int width,
  int height,
  int threshold,
) {
  final n = width * height;
  final mask = Uint8List(n)..fillRange(0, n, 1);
  final queue = Int32List(n);
  var tail = 0;
  for (var y = 0; y < height; y++) {
    final step = (y == 0 || y == height - 1) ? 1 : width - 1;
    for (var x = 0; x < width; x += step) {
      final i = y * width + x;
      if (mask[i] == 1 && distance[i] < threshold) {
        mask[i] = 0;
        queue[tail++] = i;
      }
      if (step == 0) break;
    }
  }
  for (var head = 0; head < tail; head++) {
    final i = queue[head];
    final x = i % width;
    if (x > 0 && mask[i - 1] == 1 && distance[i - 1] < threshold) {
      mask[i - 1] = 0;
      queue[tail++] = i - 1;
    }
    if (x < width - 1 && mask[i + 1] == 1 && distance[i + 1] < threshold) {
      mask[i + 1] = 0;
      queue[tail++] = i + 1;
    }
    if (i >= width && mask[i - width] == 1 && distance[i - width] < threshold) {
      mask[i - width] = 0;
      queue[tail++] = i - width;
    }
    if (i + width < n &&
        mask[i + width] == 1 &&
        distance[i + width] < threshold) {
      mask[i + width] = 0;
      queue[tail++] = i + width;
    }
  }
  return mask;
}

/// Big enclosed regions whose upper quartile is within [noise] become holes.
void reclaimHoles(
  Uint8List mask,
  Uint8List distance,
  int width,
  int height,
  int threshold,
  int minArea,
  int noise,
) {
  final histogram = Int32List(256);
  bool candidate(int i) => mask[i] == 1 && distance[i] < threshold;
  _forEachComponent(width, height, candidate, eightConnected: true, (
    queue,
    start,
    end,
  ) {
    final area = end - start;
    if (area < minArea) return;
    histogram.fillRange(0, 256, 0);
    for (var k = start; k < end; k++) {
      histogram[distance[queue[k]]]++;
    }
    if (_percentile(histogram, area, 75) > noise) return;
    for (var k = start; k < end; k++) {
      mask[queue[k]] = 0;
    }
  });
}

/// Binary erosion with a (2r+1)² square, clipped at the image edges.
Uint8List erodeMask(Uint8List mask, int width, int height, int radius) =>
    _vertical(
      _horizontal(mask, width, height, radius, erode: true),
      width,
      height,
      radius,
      erode: true,
    );

/// Binary dilation with a (2r+1)² square, clipped at the image edges.
Uint8List dilateMask(Uint8List mask, int width, int height, int radius) =>
    _vertical(
      _horizontal(mask, width, height, radius, erode: false),
      width,
      height,
      radius,
      erode: false,
    );

Uint8List openMask(Uint8List mask, int width, int height, int radius) =>
    radius <= 0
    ? mask
    : dilateMask(erodeMask(mask, width, height, radius), width, height, radius);

Uint8List closeMask(Uint8List mask, int width, int height, int radius) =>
    radius <= 0
    ? mask
    : erodeMask(dilateMask(mask, width, height, radius), width, height, radius);

/// Drops 8-connected components below [keepBp] of the largest or [minArea];
/// returns how many are kept.
int keepLargeComponents(
  Uint8List mask,
  int width,
  int height,
  int keepBp,
  int minArea,
) {
  final spans = <int>[];
  final queue = _forEachComponent(
    width,
    height,
    (i) => mask[i] == 1,
    eightConnected: true,
    (queue, start, end) => spans
      ..add(start)
      ..add(end),
  );
  var largest = 0;
  for (var k = 0; k < spans.length; k += 2) {
    final area = spans[k + 1] - spans[k];
    if (area > largest) largest = area;
  }
  var kept = 0;
  for (var k = 0; k < spans.length; k += 2) {
    final area = spans[k + 1] - spans[k];
    if (area * 10000 >= keepBp * largest && area >= minArea) {
      kept++;
      continue;
    }
    for (var j = spans[k]; j < spans[k + 1]; j++) {
      mask[queue[j]] = 0;
    }
  }
  return kept;
}

/// Fills enclosed 4-connected holes smaller than [maxArea].
void fillSmallHoles(Uint8List mask, int width, int height, int maxArea) {
  _forEachComponent(width, height, (i) => mask[i] == 0, eightConnected: false, (
    queue,
    start,
    end,
  ) {
    if (end - start >= maxArea) return;
    for (var k = start; k < end; k++) {
      final i = queue[k];
      final x = i % width;
      if (x == 0 || x == width - 1 || i < width || i >= (height - 1) * width) {
        return;
      }
    }
    for (var k = start; k < end; k++) {
      mask[queue[k]] = 1;
    }
  });
}

/// Visits [member] components in scan order as `queue[start..end)`.
Int32List _forEachComponent(
  int width,
  int height,
  bool Function(int i) member,
  void Function(Int32List queue, int start, int end) visit, {
  required bool eightConnected,
}) {
  final n = width * height;
  final seen = Uint8List(n);
  final queue = Int32List(n);
  var tail = 0;
  for (var seed = 0; seed < n; seed++) {
    if (seen[seed] == 1 || !member(seed)) continue;
    final start = tail;
    seen[seed] = 1;
    queue[tail++] = seed;
    for (var head = start; head < tail; head++) {
      final i = queue[head];
      final x = i % width;
      final y = i ~/ width;
      for (var dy = -1; dy <= 1; dy++) {
        final ny = y + dy;
        if (ny < 0 || ny >= height) continue;
        for (var dx = -1; dx <= 1; dx++) {
          if (dx == 0 && dy == 0) continue;
          if (!eightConnected && dx != 0 && dy != 0) continue;
          final nx = x + dx;
          if (nx < 0 || nx >= width) continue;
          final j = ny * width + nx;
          if (seen[j] == 1 || !member(j)) continue;
          seen[j] = 1;
          queue[tail++] = j;
        }
      }
    }
    visit(queue, start, tail);
  }
  return queue;
}

Uint8List _horizontal(
  Uint8List src,
  int width,
  int height,
  int radius, {
  required bool erode,
}) {
  final out = Uint8List(src.length);
  for (var y = 0; y < height; y++) {
    final row = y * width;
    var count = 0;
    for (var x = 0; x <= radius && x < width; x++) {
      count += src[row + x];
    }
    for (var x = 0; x < width; x++) {
      final lo = x - radius < 0 ? 0 : x - radius;
      final hi = x + radius >= width ? width - 1 : x + radius;
      final hit = erode ? count == hi - lo + 1 : count > 0;
      out[row + x] = hit ? 1 : 0;
      if (x + radius + 1 < width) count += src[row + x + radius + 1];
      if (x - radius >= 0) count -= src[row + x - radius];
    }
  }
  return out;
}

Uint8List _vertical(
  Uint8List src,
  int width,
  int height,
  int radius, {
  required bool erode,
}) {
  final out = Uint8List(src.length);
  for (var x = 0; x < width; x++) {
    var count = 0;
    for (var y = 0; y <= radius && y < height; y++) {
      count += src[y * width + x];
    }
    for (var y = 0; y < height; y++) {
      final lo = y - radius < 0 ? 0 : y - radius;
      final hi = y + radius >= height ? height - 1 : y + radius;
      final hit = erode ? count == hi - lo + 1 : count > 0;
      out[y * width + x] = hit ? 1 : 0;
      if (y + radius + 1 < height) count += src[(y + radius + 1) * width + x];
      if (y - radius >= 0) count -= src[(y - radius) * width + x];
    }
  }
  return out;
}
