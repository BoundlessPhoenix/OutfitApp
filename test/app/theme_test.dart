import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/app/theme.dart';

const _pureWhite = 0xFFFFFFFF;
const _pureBlack = 0xFF000000;

Matcher get _offWhiteOrOffBlack => isNot(anyOf(_pureWhite, _pureBlack));

List<Color> _variants(Color c) => c is CupertinoDynamicColor
    ? [
        c.color,
        c.darkColor,
        c.highContrastColor,
        c.darkHighContrastColor,
        c.elevatedColor,
        c.darkElevatedColor,
        c.highContrastElevatedColor,
        c.darkHighContrastElevatedColor,
      ]
    : [c];

void main() {
  test('no colour token is pure white or pure black in either mode', () {
    for (final (i, token) in [
      ...AppColors.all,
      ...AppThemeToggle.all,
    ].indexed) {
      for (final c in _variants(token)) {
        expect(c.toARGB32(), _offWhiteOrOffBlack, reason: 'token #$i: $c');
      }
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('the ${brightness.name} theme uses off-white and off-black', (
      tester,
    ) async {
      late CupertinoThemeData theme;
      await tester.pumpWidget(
        CupertinoTheme(
          data: AppTheme.of(brightness),
          child: Builder(
            builder: (context) {
              theme = CupertinoTheme.of(context);
              return const SizedBox();
            },
          ),
        ),
      );

      final text = theme.textTheme;
      final colors = {
        'scaffold': theme.scaffoldBackgroundColor,
        'bar': theme.barBackgroundColor,
        'primary': theme.primaryColor,
        'onPrimary': theme.primaryContrastingColor,
        'text': text.textStyle.color!,
        'navTitle': text.navTitleTextStyle.color!,
        'largeTitle': text.navLargeTitleTextStyle.color!,
        'action': text.actionTextStyle.color!,
        'tabLabel': text.tabLabelTextStyle.color!,
        'picker': text.pickerTextStyle.color!,
      };
      for (final MapEntry(:key, :value) in colors.entries) {
        expect(value.toARGB32(), _offWhiteOrOffBlack, reason: key);
      }
      expect(
        theme.scaffoldBackgroundColor,
        AppColors.pageBackground.resolveFrom(
          tester.element(find.byType(SizedBox)),
        ),
      );
    });
  }
}
