import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/widgets/app_button.dart';
import 'package:outfit_app/app/widgets/app_sheet.dart';
import 'package:outfit_app/platform/photo_source.dart';

const backgroundTip =
    'Use a plain background that contrasts with the piece, like a white dress on a dark floor.';

/// Wardrobe entry point: pick a photo, then open New Piece over the tabs.
Future<void> startAddPiece(BuildContext context, WidgetRef ref) async {
  final photo = await pickPiecePhoto(context, ref.read(photoSourceProvider));
  if (photo != null && context.mounted) {
    unawaited(context.push(AppRoutes.add, extra: photo));
  }
}

/// Asks where the photo comes from unless [origin] is given; null if the user backs out.
Future<PickedPhoto?> pickPiecePhoto(
  BuildContext context,
  PhotoSource source, {
  PhotoOrigin? origin,
}) async {
  final from =
      origin ??
      await showPhotoSourceSheet(context, canTakePhoto: source.canTakePhoto);
  if (from == null || !context.mounted) return null;
  try {
    return switch (from) {
      PhotoOrigin.camera => await source.take(),
      PhotoOrigin.library => await source.choose(),
    };
  } on CameraAccessDenied {
    if (context.mounted) await _showCameraOffSheet(context);
  } on PlatformException {
    // The picker failed to open; leave things as they were.
  }
  return null;
}

/// The background tip, then Take Photo (where there's a camera) and Choose Photo.
Future<PhotoOrigin?> showPhotoSourceSheet(
  BuildContext context, {
  required bool canTakePhoto,
}) {
  return showAppSheet<PhotoOrigin>(
    context,
    builder: (context) => AppSheetFrame(
      title: 'Add a Piece',
      message: backgroundTip,
      child: AppSheetTileGrid(
        tiles: [
          if (canTakePhoto)
            AppSheetTile(
              icon: CupertinoIcons.camera,
              label: 'Take Photo',
              onTap: () => closeAppSheet(context, PhotoOrigin.camera),
            ),
          AppSheetTile(
            icon: CupertinoIcons.photo,
            label: 'Choose Photo',
            onTap: () => closeAppSheet(context, PhotoOrigin.library),
          ),
        ],
      ),
    ),
  );
}

Future<void> _showCameraOffSheet(BuildContext context) {
  return showAppSheet<void>(
    context,
    builder: (context) => AppSheetFrame(
      title: 'Camera Is Off',
      message: 'Turn it on in Settings to take photos.',
      child: AppButton(
        label: 'OK',
        onPressed: () => closeAppSheet<void>(context),
      ),
    ),
  );
}
