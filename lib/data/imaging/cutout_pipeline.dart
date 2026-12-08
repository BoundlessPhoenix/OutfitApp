import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:outfit_app/data/imaging/background_model.dart';
import 'package:outfit_app/data/imaging/color_distance.dart';
import 'package:outfit_app/data/imaging/cutout_params.dart';
import 'package:outfit_app/data/imaging/cutout_status.dart';
import 'package:outfit_app/data/imaging/edge_refiner.dart';
import 'package:outfit_app/data/imaging/mask_builder.dart';

export 'package:outfit_app/data/imaging/cutout_params.dart';
export 'package:outfit_app/data/imaging/cutout_status.dart';

/// Numbers behind a cutout run, for logs and tests; zero where not reached.
final class CutoutMetrics {
  const CutoutMetrics({
    this.sourceWidth = 0,
    this.sourceHeight = 0,
    this.precut = false,
    this.backgroundColors = 0,
    this.threshold = 0,
    this.separabilityBp = 0,
    this.coverageBp = 0,
    this.borderForegroundBp = 0,
    this.crop,
  });

  final int sourceWidth;
  final int sourceHeight;
  final bool precut;
  final int backgroundColors;
  final int threshold;
  final int separabilityBp;
  final int coverageBp;
  final int borderForegroundBp;

  /// The cropped region of the upright source photo.
  final CropRect? crop;

  CutoutMetrics withCrop(CropRect crop) => CutoutMetrics(
    sourceWidth: sourceWidth,
    sourceHeight: sourceHeight,
    precut: precut,
    backgroundColors: backgroundColors,
    threshold: threshold,
    separabilityBp: separabilityBp,
    coverageBp: coverageBp,
    borderForegroundBp: borderForegroundBp,
    crop: crop,
  );
}

final class CutoutResult {
  const CutoutResult({
    required this.status,
    this.display,
    this.thumbnail,
    this.original,
    this.metrics = const CutoutMetrics(),
  });

  final CutoutStatus status;

  /// The cutout as an RGBA PNG; only when [status] is ok.
  final Uint8List? display;

  /// A smaller RGBA PNG of [display]; only when [status] is ok.
  final Uint8List? thumbnail;

  /// The upright photo as a JPEG, for the preview; null when unreadable.
  final Uint8List? original;
  final CutoutMetrics metrics;
}

/// The decoded photo: upright, 8-bit RGB or RGBA, long edge capped.
final class SourceImage {
  const SourceImage(this.image, {required this.inputIsUprightJpeg});

  final img.Image image;

  /// The input bytes already are a JPEG of [image], so they can be kept.
  final bool inputIsUprightJpeg;
}

/// The background model and coarse mask at working resolution.
final class CoarseCut {
  const CoarseCut({
    required this.status,
    required this.width,
    required this.height,
    required this.mask,
    required this.background,
    this.threshold = 0,
    this.separabilityBp = 0,
    this.coverageBp = 0,
    this.borderForegroundBp = 0,
  });

  final CutoutStatus status;
  final int width;
  final int height;
  final Uint8List mask;
  final List<BackgroundColor> background;
  final int threshold;
  final int separabilityBp;
  final int coverageBp;
  final int borderForegroundBp;
}

/// The cutout at display size and where it came from in the source.
final class RefinedCut {
  const RefinedCut(this.image, this.crop);

  final img.Image image;
  final CropRect crop;
}

/// Cuts the piece of clothing out of a photo on a contrasting background.
CutoutResult runCutout(
  Uint8List bytes, {
  CutoutParams params = const CutoutParams(),
}) {
  final source = decodeSource(bytes, params);
  if (source == null) {
    return const CutoutResult(status: CutoutStatus.unreadable);
  }
  final image = source.image;
  Uint8List original() =>
      source.inputIsUprightJpeg ? bytes : encodeOriginal(image, params);
  CutoutResult failed(CutoutStatus status, CutoutMetrics metrics) =>
      CutoutResult(status: status, original: original(), metrics: metrics);

  if (math.max(image.width, image.height) < params.minLongEdge) {
    return failed(
      CutoutStatus.tooSmall,
      CutoutMetrics(sourceWidth: image.width, sourceHeight: image.height),
    );
  }

  final CutoutMetrics metrics;
  final RefinedCut cut;
  final alphaMask = precutMask(image, params);
  if (alphaMask != null) {
    var opaque = 0;
    for (final a in alphaMask) {
      opaque += a;
    }
    metrics = CutoutMetrics(
      sourceWidth: image.width,
      sourceHeight: image.height,
      precut: true,
      coverageBp: opaque * 10000 ~/ alphaMask.length,
    );
    if (metrics.coverageBp < params.minCoverageBp) {
      return failed(CutoutStatus.noItem, metrics);
    }
    cut = cutPrecut(image, alphaMask, params);
  } else {
    final coarse = cutCoarse(image, params);
    metrics = CutoutMetrics(
      sourceWidth: image.width,
      sourceHeight: image.height,
      backgroundColors: coarse.background.length,
      threshold: coarse.threshold,
      separabilityBp: coarse.separabilityBp,
      coverageBp: coarse.coverageBp,
      borderForegroundBp: coarse.borderForegroundBp,
    );
    if (coarse.status != CutoutStatus.ok) {
      return failed(coarse.status, metrics);
    }
    cut = refineCutout(image, coarse, params);
  }

  final (display, thumbnail) = encodeCutout(cut.image, params);
  return CutoutResult(
    status: CutoutStatus.ok,
    display: display,
    thumbnail: thumbnail,
    original: original(),
    metrics: metrics.withCrop(cut.crop),
  );
}

/// Decodes, uprights and caps the photo; null when it can't be read.
SourceImage? decodeSource(Uint8List bytes, CutoutParams params) {
  try {
    final isJpeg = img.JpegDecoder().isValidFile(bytes);
    var decoded = isJpeg
        ? img.JpegDecoder().decode(bytes)
        : _photoDecoder(bytes)?.decode(bytes, frame: 0);
    if (decoded == null || decoded.width < 1 || decoded.height < 1) {
      return null;
    }
    decoded = _eightBitRgb(decoded);

    final exif = decoded.exif.imageIfd;
    final tag = exif.hasOrientation ? exif.orientation ?? 1 : 1;
    final orientation = tag >= 1 && tag <= 8 ? tag : 1;
    final turned = orientation >= 5;
    final width = turned ? decoded.height : decoded.width;
    final height = turned ? decoded.width : decoded.height;
    final (w, h) = fitLongEdge(width, height, params.sourceLongEdge);
    final resized = w != width || h != height;
    final img.Image upright;
    if (resized) {
      upright = img.copyResize(
        decoded,
        width: w,
        height: h,
        interpolation: img.Interpolation.average,
      );
    } else if (orientation != 1) {
      upright = img.bakeOrientation(decoded);
    } else {
      upright = decoded;
    }
    return SourceImage(
      upright,
      inputIsUprightJpeg: isJpeg && !resized && orientation == 1,
    );
  } on Object {
    return null;
  }
}

/// The photo's own alpha (1 = visible) when it is already cut out.
Uint8List? precutMask(img.Image source, CutoutParams params) {
  if (source.numChannels != 4) return null;
  final rgba = source.toUint8List();
  final n = source.width * source.height;
  final mask = Uint8List(n);
  var transparent = 0;
  for (var i = 0; i < n; i++) {
    if (rgba[i * 4 + 3] == 0) {
      transparent++;
    } else {
      mask[i] = 1;
    }
  }
  return transparent * 10000 >= params.precutTransparentBp * n ? mask : null;
}

/// Crops an already cut-out photo and scales it for display.
RefinedCut cutPrecut(img.Image source, Uint8List mask, CutoutParams params) {
  final crop = cropAroundMask(
    mask,
    source.width,
    source.height,
    source.width,
    source.height,
    params,
  )!;
  var cut = img.copyCrop(
    source,
    x: crop.left,
    y: crop.top,
    width: crop.width,
    height: crop.height,
  );
  final (w, h) = fitLongEdge(crop.width, crop.height, params.displayLongEdge);
  if (w != crop.width || h != crop.height) {
    cut = resizeRgba(cut, w, h);
  } else {
    final rgba = cut.toUint8List();
    for (var p = 3; p < rgba.length; p += 4) {
      if (rgba[p] == 0) rgba.fillRange(p - 3, p, 0);
    }
  }
  return RefinedCut(cut..iccProfile = source.iccProfile, crop);
}

/// Working image, background model and coarse mask.
CoarseCut cutCoarse(img.Image source, CutoutParams params) {
  final (w, h) = fitLongEdge(source.width, source.height, params.workLongEdge);
  final work = w == source.width && h == source.height
      ? source
      : img.copyResize(
          source,
          width: w,
          height: h,
          interpolation: img.Interpolation.average,
        );
  final rgb = boxBlur3(work.getBytes(order: img.ChannelOrder.rgb), w, h);
  final ycc = rgbToYcc(rgb);
  final model = buildBackgroundModel(rgb, ycc, w, h, params);
  if (model.backgroundSegments < params.minBackgroundSegments) {
    return CoarseCut(
      status: CutoutStatus.clutteredBackground,
      width: w,
      height: h,
      mask: Uint8List(w * h),
      background: model.colors,
    );
  }
  final built = buildMask(ycc, w, h, model.colors, params);
  return CoarseCut(
    status: built.status,
    width: w,
    height: h,
    mask: built.mask,
    background: model.colors,
    threshold: built.threshold,
    separabilityBp: built.separabilityBp,
    coverageBp: built.coverageBp,
    borderForegroundBp: built.borderForegroundBp,
  );
}

/// Crops the source around the coarse mask and refines its edges.
RefinedCut refineCutout(
  img.Image source,
  CoarseCut coarse,
  CutoutParams params,
) {
  final crop = cropAroundMask(
    coarse.mask,
    coarse.width,
    coarse.height,
    source.width,
    source.height,
    params,
  )!;
  var cut = img.copyCrop(
    source,
    x: crop.left,
    y: crop.top,
    width: crop.width,
    height: crop.height,
  );
  final (w, h) = fitLongEdge(crop.width, crop.height, params.displayLongEdge);
  if (w != crop.width || h != crop.height) {
    cut = img.copyResize(
      cut,
      width: w,
      height: h,
      interpolation: img.Interpolation.average,
    );
  }
  final rgb = cut.getBytes(order: img.ChannelOrder.rgb);
  final alpha = refineAlpha(
    rgb: rgb,
    width: w,
    height: h,
    mask: coarse.mask,
    maskWidth: coarse.width,
    maskHeight: coarse.height,
    crop: crop,
    sourceWidth: source.width,
    sourceHeight: source.height,
    background: coarse.background,
    threshold: coarse.threshold,
    params: params,
  );
  final rgba = unmixToRgba(rgb, alpha, coarse.background);
  final out = img.Image.fromBytes(
    width: w,
    height: h,
    bytes: rgba.buffer,
    numChannels: 4,
  )..iccProfile = source.iccProfile;
  return RefinedCut(out, crop);
}

/// Display and thumbnail PNGs of an RGBA cutout.
(Uint8List, Uint8List) encodeCutout(img.Image cut, CutoutParams params) {
  final display = img.encodePng(cut, level: params.pngLevel);
  final (w, h) = fitLongEdge(cut.width, cut.height, params.thumbnailLongEdge);
  if (w == cut.width && h == cut.height) return (display, display);
  final thumbnail = img.encodePng(
    resizeRgba(cut, w, h),
    level: params.pngLevel,
  );
  return (display, thumbnail);
}

/// The upright source as a JPEG without metadata (colour profile kept).
Uint8List encodeOriginal(img.Image source, CutoutParams params) {
  final rgb = source.getBytes(order: img.ChannelOrder.rgb);
  final plain = img.Image.fromBytes(
    width: source.width,
    height: source.height,
    bytes: rgb.buffer,
    bytesOffset: rgb.offsetInBytes,
    numChannels: 3,
  )..iccProfile = source.iccProfile;
  return img.encodeJpg(
    plain,
    quality: params.jpegQuality,
    chroma: img.JpegChroma.yuv420,
  );
}

/// 3x3 box blur of interleaved RGB, edges replicated, rounded to nearest.
Uint8List boxBlur3(Uint8List rgb, int width, int height) {
  final rows = Uint16List(rgb.length);
  for (var y = 0; y < height; y++) {
    final row = y * width * 3;
    for (var x = 0; x < width; x++) {
      final l = row + (x > 0 ? x - 1 : 0) * 3;
      final c = row + x * 3;
      final r = row + (x < width - 1 ? x + 1 : x) * 3;
      for (var k = 0; k < 3; k++) {
        rows[c + k] = rgb[l + k] + rgb[c + k] + rgb[r + k];
      }
    }
  }
  final out = Uint8List(rgb.length);
  final stride = width * 3;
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

// Photo formats with a magic number; TGA and friends would accept junk.
img.Decoder? _photoDecoder(Uint8List bytes) {
  for (final decoder in <img.Decoder>[
    img.PngDecoder(),
    img.WebPDecoder(),
    img.GifDecoder(),
    img.BmpDecoder(),
    img.TiffDecoder(),
  ]) {
    if (decoder.isValidFile(bytes)) return decoder;
  }
  return null;
}

img.Image _eightBitRgb(img.Image image) {
  if (image.format == img.Format.uint8 &&
      !image.hasPalette &&
      (image.numChannels == 3 || image.numChannels == 4)) {
    return image;
  }
  return image.convert(
    format: img.Format.uint8,
    numChannels: image.hasAlpha ? 4 : 3,
  );
}
