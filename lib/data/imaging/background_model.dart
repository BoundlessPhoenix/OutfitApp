import 'dart:math' as math;
import 'dart:typed_data';

import 'package:outfit_app/data/imaging/color_distance.dart';
import 'package:outfit_app/data/imaging/cutout_params.dart';

/// One background colour, in Y'CbCr and RGB, with its border segment count.
final class BackgroundColor {
  const BackgroundColor({
    required this.y,
    required this.cb,
    required this.cr,
    required this.r,
    required this.g,
    required this.b,
    required this.segments,
    required this.shadowTolerance,
  });

  final int y;
  final int cb;
  final int cr;
  final int r;
  final int g;
  final int b;
  final int segments;
  final int shadowTolerance;

  /// Shadow-aware distance from a pixel to this colour.
  int distanceTo(int y, int cb, int cr) =>
      backgroundDistance(y, cb, cr, this.y, this.cb, this.cr, shadowTolerance);

  int plainDistanceTo(int y, int cb, int cr) =>
      colorDistance(y, cb, cr, this.y, this.cb, this.cr);
}

/// The background colours found on the image border, largest cluster first.
final class BackgroundModel {
  const BackgroundModel({
    required this.colors,
    required this.backgroundSegments,
    required this.segmentCount,
  });

  final List<BackgroundColor> colors;

  /// Border segments that belong to one of [colors].
  final int backgroundSegments;
  final int segmentCount;
}

/// Per-channel medians (Y, Cb, Cr, R, G, B) of one border segment.
typedef SegmentMedians = List<int>;

/// Clusters the border segment medians of a [width]x[height] image.
BackgroundModel buildBackgroundModel(
  Uint8List rgb,
  Uint8List ycc,
  int width,
  int height,
  CutoutParams params,
) {
  final segments = borderSegmentMedians(rgb, ycc, width, height, params);
  final clusters = <List<int>>[];
  for (var s = 0; s < segments.length; s++) {
    final m = segments[s];
    final home = clusters.indexWhere((c) {
      final seed = segments[c.first];
      return colorDistance(m[0], m[1], m[2], seed[0], seed[1], seed[2]) <=
          params.clusterDistance;
    });
    if (home < 0) {
      clusters.add([s]);
    } else {
      clusters[home].add(s);
    }
  }

  final kept =
      clusters.where((c) => c.length >= params.minClusterSegments).toList()
        ..sort((a, b) {
          final bySize = b.length.compareTo(a.length);
          return bySize != 0 ? bySize : a.first.compareTo(b.first);
        });
  final chosen = kept.take(params.maxBackgroundColors).toList();
  return BackgroundModel(
    colors: [
      for (final c in chosen)
        BackgroundColor(
          y: _median(c, segments, 0),
          cb: _median(c, segments, 1),
          cr: _median(c, segments, 2),
          r: _median(c, segments, 3),
          g: _median(c, segments, 4),
          b: _median(c, segments, 5),
          segments: c.length,
          shadowTolerance: params.shadowChromaTolerance,
        ),
    ],
    backgroundSegments: chosen.fold(0, (sum, c) => sum + c.length),
    segmentCount: segments.length,
  );
}

/// Medians of the border segments, clockwise from the top-left corner.
List<SegmentMedians> borderSegmentMedians(
  Uint8List rgb,
  Uint8List ycc,
  int width,
  int height,
  CutoutParams params,
) {
  final shortSide = math.min(width, height);
  final band = math.min(
    math.max(params.minBorderBand, shortSide * params.borderBandBp ~/ 10000),
    shortSide,
  );
  final n = params.segmentsPerSide;
  final out = <SegmentMedians>[];
  // Each rect is (left, top, right, bottom), exclusive at right and bottom.
  for (var i = 0; i < n; i++) {
    out.add(
      _medians(rgb, ycc, width, i * width ~/ n, 0, (i + 1) * width ~/ n, band),
    );
  }
  for (var i = 0; i < n; i++) {
    out.add(
      _medians(
        rgb,
        ycc,
        width,
        width - band,
        i * height ~/ n,
        width,
        (i + 1) * height ~/ n,
      ),
    );
  }
  for (var i = n - 1; i >= 0; i--) {
    out.add(
      _medians(
        rgb,
        ycc,
        width,
        i * width ~/ n,
        height - band,
        (i + 1) * width ~/ n,
        height,
      ),
    );
  }
  for (var i = n - 1; i >= 0; i--) {
    out.add(
      _medians(
        rgb,
        ycc,
        width,
        0,
        i * height ~/ n,
        band,
        (i + 1) * height ~/ n,
      ),
    );
  }
  return out;
}

/// Lowest value whose cumulative count reaches half of [count].
int lowerMedian(Int32List histogram, int offset, int count) {
  var cumulative = 0;
  for (var v = 0; v < 256; v++) {
    cumulative += histogram[offset + v];
    if (cumulative * 2 >= count) return v;
  }
  return 255;
}

SegmentMedians _medians(
  Uint8List rgb,
  Uint8List ycc,
  int width,
  int left,
  int top,
  int right,
  int bottom,
) {
  final histogram = Int32List(6 * 256);
  var count = 0;
  for (var y = top; y < bottom; y++) {
    for (var x = left; x < right; x++) {
      final p = (y * width + x) * 3;
      histogram[ycc[p]]++;
      histogram[256 + ycc[p + 1]]++;
      histogram[512 + ycc[p + 2]]++;
      histogram[768 + rgb[p]]++;
      histogram[1024 + rgb[p + 1]]++;
      histogram[1280 + rgb[p + 2]]++;
      count++;
    }
  }
  return [for (var c = 0; c < 6; c++) lowerMedian(histogram, c * 256, count)];
}

int _median(List<int> cluster, List<SegmentMedians> segments, int channel) {
  final values = [for (final s in cluster) segments[s][channel]]
    ..sort((a, b) => a.compareTo(b));
  return values[(values.length - 1) ~/ 2];
}
