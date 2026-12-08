import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/app_shortcuts.dart';
import 'package:outfit_app/app/theme.dart';

void main() {
  testWidgets(
    'a text field still moves its caret with arrow keys',
    (tester) async {
      final text = TextEditingController(text: 'abc');
      final focus = FocusNode();
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          shortcuts: appShortcuts(),
          home: Center(
            child: EditableText(
              controller: text,
              focusNode: focus,
              style: const TextStyle(fontSize: 14),
              cursorColor: AppColors.accent,
              backgroundCursorColor: AppColors.separator,
            ),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pump();
      text.selection = const TextSelection.collapsed(offset: 3);
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(text.selection, const TextSelection.collapsed(offset: 2));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(
        text.selection,
        const TextSelection(baseOffset: 2, extentOffset: 1),
      );
      expect(focus.hasPrimaryFocus, isTrue);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.windows,
      TargetPlatform.iOS,
    }),
  );
}
