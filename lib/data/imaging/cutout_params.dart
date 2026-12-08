/// Every tunable of the cutout pipeline. Fractions are basis points (1/10 000).
final class CutoutParams {
  const CutoutParams({
    this.minLongEdge = 200,
    this.sourceLongEdge = 2048,
    this.workLongEdge = 512,
    this.displayLongEdge = 1200,
    this.thumbnailLongEdge = 400,
    this.precutTransparentBp = 200,
    this.borderBandBp = 200,
    this.minBorderBand = 3,
    this.segmentsPerSide = 4,
    this.clusterDistance = 20,
    this.shadowChromaTolerance = 12,
    this.minClusterSegments = 3,
    this.maxBackgroundColors = 3,
    this.minBackgroundSegments = 4,
    this.minThreshold = 12,
    this.maxThreshold = 64,
    this.minSeparabilityBp = 5500,
    this.holeAreaBp = 40,
    this.holeNoiseMargin = 4,
    this.openRadius = 1,
    this.closeRadius = 2,
    this.keepComponentBp = 1500,
    this.minComponentBp = 20,
    this.minCoverageBp = 50,
    this.maxCoverageBp = 8500,
    this.maxBorderForegroundBp = 4000,
    this.cropMarginBp = 300,
    this.minCropMargin = 4,
    this.edgeBand = 3,
    this.minEdgeSoftness = 4,
    this.pngLevel = 6,
    this.jpegQuality = 90,
    this.maxSourcePixels = 50000000,
  });

  final int minLongEdge;
  final int sourceLongEdge;

  final int workLongEdge;
  final int displayLongEdge;
  final int thumbnailLongEdge;
  final int precutTransparentBp;

  /// Border band width, as a share of the working image's short side.
  final int borderBandBp;
  final int minBorderBand;
  final int segmentsPerSide;
  final int clusterDistance;

  /// Chroma drift still treated as a shadow on the background.
  final int shadowChromaTolerance;
  final int minClusterSegments;
  final int maxBackgroundColors;
  final int minBackgroundSegments;
  final int minThreshold;
  final int maxThreshold;
  final int minSeparabilityBp;

  /// Min area of a kept enclosed hole; smaller leftover holes are filled.
  final int holeAreaBp;

  /// Added to twice the floor's median distance to accept a hole.
  final int holeNoiseMargin;
  final int openRadius;
  final int closeRadius;

  /// Components smaller than this share of the largest one are dropped.
  final int keepComponentBp;
  final int minComponentBp;
  final int minCoverageBp;
  final int maxCoverageBp;
  final int maxBorderForegroundBp;

  /// Crop margin, as a share of the source's long edge.
  final int cropMarginBp;
  final int minCropMargin;
  final int edgeBand;
  final int minEdgeSoftness;
  final int pngLevel;
  final int jpegQuality;

  /// Bigger photos are refused before decoding, to bound memory.
  final int maxSourcePixels;
}
