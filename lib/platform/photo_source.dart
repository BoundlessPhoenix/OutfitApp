import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// A photo the user just took or chose. The file isn't ours: read it, never change it.
@immutable
class PickedPhoto {
  const PickedPhoto(this.path);

  final String path;

  @override
  bool operator ==(Object other) => other is PickedPhoto && other.path == path;

  @override
  int get hashCode => path.hashCode;
}

/// Where a photo comes from.
enum PhotoOrigin { camera, library }

/// The camera is switched off for this app in Settings.
class CameraAccessDenied implements Exception {
  const CameraAccessDenied();
}

/// Takes or chooses one photo; null when the user cancels.
abstract interface class PhotoSource {
  /// False where there's no camera to drive (Windows).
  bool get canTakePhoto;

  /// Throws [CameraAccessDenied] when the camera is off for this app.
  Future<PickedPhoto?> take();

  Future<PickedPhoto?> choose();
}

final photoSourceProvider = Provider<PhotoSource>(
  (ref) => ImagePickerPhotoSource(),
);

/// image_picker: native camera and photo picker on iOS, a file dialog on Windows.
class ImagePickerPhotoSource implements PhotoSource {
  ImagePickerPhotoSource([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  // iOS scales natively, which saves decode time; Windows ignores the size.
  static const double _maxEdge = 2048;
  static const int _quality = 92;

  @override
  bool get canTakePhoto => _picker.supportsImageSource(ImageSource.camera);

  @override
  Future<PickedPhoto?> take() async {
    try {
      return await _pick(ImageSource.camera);
    } on PlatformException catch (e) {
      if (e.code.startsWith('camera_access')) throw const CameraAccessDenied();
      rethrow;
    }
  }

  @override
  Future<PickedPhoto?> choose() => _pick(ImageSource.gallery);

  Future<PickedPhoto?> _pick(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: _maxEdge,
      maxHeight: _maxEdge,
      imageQuality: _quality,
      // Keeps the iOS photo picker from asking for library access.
      requestFullMetadata: false,
    );
    return file == null ? null : PickedPhoto(file.path);
  }
}
