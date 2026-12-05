import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';

/// iOS scrolling everywhere, plus mouse drag so tab swipes work in the desktop preview.
class AppScrollBehavior extends CupertinoScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.mouse,
    PointerDeviceKind.unknown,
  };
}
