import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/widgets/app_button.dart';
import 'package:outfit_app/app/widgets/app_sheet.dart';
import 'package:outfit_app/platform/photo_source.dart';

const backgroundTip =
    'Use a plain background that contrasts with the piece, like a white dress on a dark floor.';

/// Opens New Piece; from another tab it jumps to Wardrobe first, so closing lands there.
Future<void> openAddPiece(BuildContext context) async {
  final router = GoRouter.of(context);
  final shell = StatefulNavigationShell.maybeOf(context);
  final wardrobe = appTabs.indexWhere((t) => t.path == AppRoutes.wardrobe);
  if (shell != null && shell.currentIndex != wardrobe) {
    shell.goBranch(wardrobe);
    // Push on top of the new tab, not the one being left.
    await WidgetsBinding.instance.endOfFrame;
  }
  unawaited(router.push(AppRoutes.add));
}

/// Takes or chooses one photo; null if the user backs out or the picker fails.
Future<PickedPhoto?> pickPiecePhoto(
  BuildContext context,
  PhotoSource source,
  PhotoOrigin origin,
) async {
  try {
    return switch (origin) {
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
