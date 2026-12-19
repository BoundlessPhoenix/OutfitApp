import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:outfit_app/data/imaging/edge_refiner.dart';
import 'package:outfit_app/data/imaging/mask_builder.dart';
import 'package:outfit_app/data/imaging/oklab.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// Bump when the measurements change: the next launch re-analyzes every piece.
const analysisVersion = 1;

// OKLab distances with 1.0 = 4096; shares in basis points.
const _longEdge = 256;
const _maxSeeds = 6;
const _iterations = 10;
const _seedDistance = 328;
const _seedMinBp = 100;
const _mergeDistance = 246;
const _chromaticFloor = 164;
const _shadeHue = 1500;
const _minShareBp = 500;
const _maxColors = 4;
const _edgeStep = 246;

/// Colors, pattern and silhouette of an RGBA cutout, measured at a 256 px long edge.
PieceAnalysis analyzeCutout(img.Image cutout) {
  final p3 = _isDisplayP3(cutout.iccProfile);
  final (w, h) = fitLongEdge(cutout.width, cutout.height, _longEdge);
  final small = w == cutout.width && h == cutout.height
      ? cutout
      : resizeRgba(cutout, w, h);
  final rgba = small.getBytes(order: img.ChannelOrder.rgba);
  final n = w * h;
  final opaque = Uint8List(n);
  final solid = Uint8List(n);
  for (var i = 0; i < n; i++) {
    final alpha = rgba[i * 4 + 3];
    if (alpha == 255) opaque[i] = 1;
    if (alpha >= 128) solid[i] = 1;
  }
  // Eroded, so edge blends with the floor don't count as colors.
  final interior = erodeMask(opaque, w, h, 1);
  final toLms = p3 ? p3ToLms : srgbToLms;
  final lab = Int32List(n * 3);
  var total = 0;
  for (var i = 0; i < n; i++) {
    if (interior[i] == 0) continue;
    total++;
    okLab(rgba[i * 4], rgba[i * 4 + 1], rgba[i * 4 + 2], toLms, lab, i * 3);
  }
  final (clusters, labels) = _cluster(lab, interior, total);
  final (edge, strong, fragmentation) = _pattern(
    lab,
    labels,
    w,
    h,
    clusters.length,
  );
  final (aspect, twoRun, legs) = _silhouette(solid, w, h);
  return PieceAnalysis(
    colors: [
      for (final c in clusters)
        MeasuredColor(l: c.l, a: c.a, b: c.b, share: c.count * 10000 ~/ total),
    ].where((c) => c.share >= _minShareBp).take(_maxColors).toList(),
    edge: edge,
    strong: strong,
    fragmentation: fragmentation,
    aspect: aspect,
    twoRun: twoRun,
    legs: legs,
    p3: p3,
  );
}

// Apple's profile names itself in ASCII (ICC v2) or UTF-16BE (ICC v4).
bool _isDisplayP3(img.IccProfile? profile) {
  if (profile == null) return false;
  final text = String.fromCharCodes(profile.decompressed());
  return text.contains('Display P3') ||
      text.contains('\x00D\x00i\x00s\x00p\x00l\x00a\x00y\x00 \x00P\x003');
}

final class _Cluster {
  _Cluster(this.l, this.a, this.b);

  int l;
  int a;
  int b;
  int count = 0;

  int get chroma => isqrt(a * a + b * b);
}

// L counts half, so shading spreads a cluster instead of splitting it.
int _distance(int l1, int a1, int b1, int l2, int a2, int b2) {
  final dl = l1 - l2;
  final da = a1 - a2;
  final db = b1 - b2;
  return ((dl * dl) >> 2) + da * da + db * db;
}

int _roundDiv(int sum, int n) =>
    sum >= 0 ? (sum + n ~/ 2) ~/ n : -((-sum + n ~/ 2) ~/ n);

/// K-means from histogram seeds with fixed iterations, then merges; biggest first.
(List<_Cluster>, Int8List) _cluster(
  Int32List lab,
  Uint8List interior,
  int total,
) {
  final n = interior.length;
  final labels = Int8List(n)..fillRange(0, n, -1);
  if (total == 0) return (<_Cluster>[], labels);

  // Seeds: means of the fullest (L, a, b) bins of 8x16x16, far enough apart.
  int clamp(int v, int max) => v < 0 ? 0 : (v > max ? max : v);
  final binCount = Int32List(8 * 16 * 16);
  final binSum = List<int>.filled(binCount.length * 3, 0);
  for (var i = 0; i < n; i++) {
    if (interior[i] == 0) continue;
    final p = i * 3;
    final bin =
        (clamp(lab[p] >> 9, 7) << 8) |
        (clamp((lab[p + 1] + 2048) >> 8, 15) << 4) |
        clamp((lab[p + 2] + 2048) >> 8, 15);
    binCount[bin]++;
    binSum[bin * 3] += lab[p];
    binSum[bin * 3 + 1] += lab[p + 1];
    binSum[bin * 3 + 2] += lab[p + 2];
  }
  final bins =
      [
        for (var bin = 0; bin < binCount.length; bin++)
          if (binCount[bin] > 0) bin,
      ]..sort((x, y) {
        final byCount = binCount[y].compareTo(binCount[x]);
        return byCount != 0 ? byCount : x.compareTo(y);
      });
  final centres = <_Cluster>[];
  for (final bin in bins) {
    final count = binCount[bin];
    if (centres.length == _maxSeeds ||
        (centres.isNotEmpty && count * 10000 < _seedMinBp * total)) {
      break;
    }
    final l = _roundDiv(binSum[bin * 3], count);
    final a = _roundDiv(binSum[bin * 3 + 1], count);
    final b = _roundDiv(binSum[bin * 3 + 2], count);
    if (centres.every(
      (c) => _distance(l, a, b, c.l, c.a, c.b) >= _seedDistance * _seedDistance,
    )) {
      centres.add(_Cluster(l, a, b));
    }
  }

  // Nearest centre per pixel; a tie goes to the lower index.
  void assign() {
    for (var i = 0; i < n; i++) {
      if (interior[i] == 0) continue;
      final p = i * 3;
      var best = 0;
      var bestDistance = -1;
      for (var c = 0; c < centres.length; c++) {
        final centre = centres[c];
        final d = _distance(
          lab[p],
          lab[p + 1],
          lab[p + 2],
          centre.l,
          centre.a,
          centre.b,
        );
        if (bestDistance < 0 || d < bestDistance) {
          bestDistance = d;
          best = c;
        }
      }
      labels[i] = best;
    }
  }

  for (var iteration = 0; iteration < _iterations; iteration++) {
    assign();
    final sums = List<int>.filled(centres.length * 4, 0);
    for (var i = 0; i < n; i++) {
      final c = labels[i];
      if (c < 0) continue;
      sums[c * 4] += lab[i * 3];
      sums[c * 4 + 1] += lab[i * 3 + 1];
      sums[c * 4 + 2] += lab[i * 3 + 2];
      sums[c * 4 + 3]++;
    }
    for (final (c, centre) in centres.indexed) {
      final count = sums[c * 4 + 3];
      centre.count = count;
      if (count == 0) continue;
      centre
        ..l = _roundDiv(sums[c * 4], count)
        ..a = _roundDiv(sums[c * 4 + 1], count)
        ..b = _roundDiv(sums[c * 4 + 2], count);
    }
  }
  centres.removeWhere((c) => c.count == 0);

  // Merges the closest mergeable pair until none is left.
  while (centres.length > 1) {
    var bi = -1;
    var bj = -1;
    var bestDistance = 0;
    for (var i = 0; i < centres.length; i++) {
      for (var j = i + 1; j < centres.length; j++) {
        final x = centres[i];
        final y = centres[j];
        final d = _distance(x.l, x.a, x.b, y.l, y.a, y.b);
        if (d >= _mergeDistance * _mergeDistance && !_sameInShade(x, y)) {
          continue;
        }
        if (bi < 0 || d < bestDistance) {
          bi = i;
          bj = j;
          bestDistance = d;
        }
      }
    }
    if (bi < 0) break;
    final x = centres[bi];
    final y = centres.removeAt(bj);
    final count = x.count + y.count;
    x
      ..l = _roundDiv(x.l * x.count + y.l * y.count, count)
      ..a = _roundDiv(x.a * x.count + y.a * y.count, count)
      ..b = _roundDiv(x.b * x.count + y.b * y.count, count)
      ..count = count;
  }
  centres.sort((x, y) {
    final byCount = y.count.compareTo(x.count);
    if (byCount != 0) return byCount;
    final byL = x.l.compareTo(y.l);
    if (byL != 0) return byL;
    final byA = x.a.compareTo(y.a);
    return byA != 0 ? byA : x.b.compareTo(y.b);
  });
  assign();
  return (centres, labels);
}

// One color in light and in shade: lightness drops, hue and C/L stay.
bool _sameInShade(_Cluster x, _Cluster y) {
  final lo = x.l < y.l ? x : y;
  final hi = x.l < y.l ? y : x;
  final cLo = lo.chroma;
  final cHi = hi.chroma;
  if (cLo < _chromaticFloor && cHi < _chromaticFloor) {
    return lo.l * 10 >= hi.l * 8;
  }
  if (cLo < _chromaticFloor || cHi < _chromaticFloor) return false;
  final hueGap = (hue100(lo.a, lo.b) - hue100(hi.a, hi.b)).abs();
  if ((hueGap > 18000 ? 36000 - hueGap : hueGap) > _shadeHue) return false;
  if (lo.l * 10 < hi.l * 7) return false;
  final sLo = cLo * 4096 ~/ lo.l;
  final sHi = cHi * 4096 ~/ hi.l;
  return (sLo - sHi).abs() * 4 <= (sLo > sHi ? sLo : sHi);
}

/// Shares of interior neighbour pairs with a step over 0.06 and 0.12, and fragmentation x100.
(int, int, int) _pattern(
  Int32List lab,
  Int8List labels,
  int w,
  int h,
  int clusterCount,
) {
  // 3x3 mode filter of the labels; a tie keeps the pixel's own label.
  final filtered = Int8List(w * h)..fillRange(0, w * h, -1);
  final votes = Int32List(clusterCount);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (labels[i] < 0) continue;
      votes.fillRange(0, clusterCount, 0);
      for (var yy = y - 1; yy <= y + 1; yy++) {
        if (yy < 0 || yy >= h) continue;
        for (var xx = x - 1; xx <= x + 1; xx++) {
          if (xx < 0 || xx >= w) continue;
          final label = labels[yy * w + xx];
          if (label >= 0) votes[label]++;
        }
      }
      var best = labels[i];
      for (var c = 0; c < clusterCount; c++) {
        if (votes[c] > votes[best]) best = c;
      }
      filtered[i] = best;
    }
  }
  var pairs = 0;
  var edges = 0;
  var strong = 0;
  var transitions = 0;
  const edge2 = _edgeStep * _edgeStep;
  void pair(int i, int j) {
    if (filtered[i] < 0 || filtered[j] < 0) return;
    pairs++;
    final dl = lab[i * 3] - lab[j * 3];
    final da = lab[i * 3 + 1] - lab[j * 3 + 1];
    final db = lab[i * 3 + 2] - lab[j * 3 + 2];
    final d = dl * dl + da * da + db * db;
    if (d > edge2) edges++;
    if (d > 4 * edge2) strong++;
    if (filtered[i] != filtered[j]) transitions++;
  }

  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (x + 1 < w) pair(i, i + 1);
      if (y + 1 < h) pair(i, i + w);
    }
  }
  // Label boundary over 4 sqrt(pixels outside the main color): one blob is about 100.
  final counts = Int32List(clusterCount);
  var core = 0;
  for (final label in filtered) {
    if (label < 0) continue;
    core++;
    counts[label]++;
  }
  var dominant = 0;
  for (final count in counts) {
    if (count > dominant) dominant = count;
  }
  final root = isqrt(core - dominant);
  return (
    pairs == 0 ? 0 : edges * 10000 ~/ pairs,
    pairs == 0 ? 0 : strong * 10000 ~/ pairs,
    root == 0 ? 0 : transitions * 100 ~/ (4 * root),
  );
}

/// Height x100 over width, and shares of rows with 2+ runs and of the legs above the hem.
(int, int, int) _silhouette(Uint8List solid, int w, int h) {
  var x0 = w;
  var y0 = h;
  var x1 = -1;
  var y1 = -1;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (solid[y * w + x] == 0) continue;
      if (x < x0) x0 = x;
      if (x > x1) x1 = x;
      if (y < y0) y0 = y;
      y1 = y;
    }
  }
  if (x1 < 0) return (0, 0, 0);
  final bw = x1 - x0 + 1;
  final bh = y1 - y0 + 1;
  // Runs per row, ignoring gaps and runs under 3% of the box width.
  final minGap = bw * 300 ~/ 10000 + 1;
  final runs = Int32List(bh);
  for (var r = 0; r < bh; r++) {
    final row = (y0 + r) * w;
    var count = 0;
    var start = -1;
    var last = -1;
    for (var x = x0; x <= x1; x++) {
      if (solid[row + x] == 0) continue;
      if (start < 0) {
        start = x;
      } else if (x - last - 1 >= minGap) {
        if (last - start + 1 >= minGap) count++;
        start = x;
      }
      last = x;
    }
    if (start >= 0 && last - start + 1 >= minGap) count++;
    runs[r] = count;
  }
  // Legs: the lowest unbroken stretch of 2+-run rows (5% slack), from 3% above the hem.
  var legStart = bh;
  var misses = 0;
  final slack = bh * 500 ~/ 10000 + 1;
  for (var r = bh - 1 - bh * 300 ~/ 10000; r >= 0; r--) {
    if (runs[r] >= 2) {
      legStart = r;
      misses = 0;
    } else if (++misses > slack) {
      break;
    }
  }
  var twoRun = 0;
  for (final count in runs) {
    if (count >= 2) twoRun++;
  }
  return (
    bh * 100 ~/ bw,
    twoRun * 10000 ~/ bh,
    legStart >= bh ? 0 : 10000 - legStart * 10000 ~/ bh,
  );
}
