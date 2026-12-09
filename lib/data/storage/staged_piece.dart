import 'package:flutter/foundation.dart';
import 'package:outfit_app/data/imaging/cutout_status.dart';

/// A piece whose files sit in `staging/<id>/`, waiting for Save or Cancel.
@immutable
class StagedPiece {
  const StagedPiece({
    required this.id,
    this.status = CutoutStatus.ok,
    this.previewPath,
  });

  final String id;
  final CutoutStatus status;

  /// Relative path of the image to show: the cutout when ok, else the photo.
  final String? previewPath;

  /// Only an ok piece has the files Save needs.
  bool get isCutout => status == CutoutStatus.ok;

  @override
  bool operator ==(Object other) =>
      other is StagedPiece &&
      other.id == id &&
      other.status == status &&
      other.previewPath == previewPath;

  @override
  int get hashCode => Object.hash(id, status, previewPath);
}
