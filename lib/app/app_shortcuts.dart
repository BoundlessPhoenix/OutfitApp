import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The platform's default shortcuts, except arrow keys do nothing (text fields still get them).
Map<ShortcutActivator, Intent> appShortcuts() => {
  for (final MapEntry(:key, :value) in WidgetsApp.defaultShortcuts.entries)
    if (!(key.triggers?.any(_ArrowKeys.keys.contains) ?? false)) key: value,
  const _ArrowKeys(): const DoNothingAndStopPropagationIntent(),
};

/// Any arrow key, with any modifiers.
class _ArrowKeys extends ShortcutActivator {
  const _ArrowKeys();

  static const keys = [
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
  ];

  @override
  Iterable<LogicalKeyboardKey> get triggers => keys;

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      event is! KeyUpEvent && keys.contains(event.logicalKey);

  @override
  String debugDescribeKeys() => 'Any arrow key';
}
