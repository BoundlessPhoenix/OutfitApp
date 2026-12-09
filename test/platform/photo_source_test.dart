import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:outfit_app/platform/photo_source.dart';

class _FakePicker extends ImagePickerPlatform {
  final calls = <(ImageSource, ImagePickerOptions)>[];
  bool camera = true;
  String? result = 'picked/photo.jpg';
  PlatformException? error;

  @override
  bool supportsImageSource(ImageSource source) =>
      source == ImageSource.gallery || camera;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    calls.add((source, options));
    if (error case final e?) throw e;
    final path = result;
    return path == null ? null : XFile(path);
  }
}

void main() {
  late _FakePicker picker;
  late ImagePickerPlatform original;

  setUp(() {
    original = ImagePickerPlatform.instance;
    picker = _FakePicker();
    ImagePickerPlatform.instance = picker;
  });

  tearDown(() => ImagePickerPlatform.instance = original);

  test('both sources ask for no metadata and a 2048 px photo', () async {
    final source = ImagePickerPhotoSource();
    expect(await source.take(), const PickedPhoto('picked/photo.jpg'));
    expect(await source.choose(), const PickedPhoto('picked/photo.jpg'));

    expect(picker.calls.map((c) => c.$1), [
      ImageSource.camera,
      ImageSource.gallery,
    ]);
    for (final (_, options) in picker.calls) {
      // Keeps GPS out and the iOS library prompt away.
      expect(options.requestFullMetadata, isFalse);
      expect(options.maxWidth, 2048);
      expect(options.maxHeight, 2048);
      expect(options.imageQuality, 92);
    }
  });

  test('a cancelled picker gives null', () async {
    picker.result = null;
    expect(await ImagePickerPhotoSource().choose(), isNull);
  });

  test('canTakePhoto follows the platform', () {
    expect(ImagePickerPhotoSource().canTakePhoto, isTrue);
    picker.camera = false;
    expect(ImagePickerPhotoSource().canTakePhoto, isFalse);
  });

  test('camera access errors become CameraAccessDenied', () async {
    for (final code in ['camera_access_denied', 'camera_access_restricted']) {
      picker.error = PlatformException(code: code);
      await expectLater(
        ImagePickerPhotoSource().take(),
        throwsA(isA<CameraAccessDenied>()),
      );
    }
  });

  test('other picker errors pass through', () async {
    picker.error = PlatformException(code: 'invalid_image');
    await expectLater(
      ImagePickerPhotoSource().take(),
      throwsA(isA<PlatformException>()),
    );
  });
}
