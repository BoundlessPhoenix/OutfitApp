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

  test('clothes sit on off-white in both modes, dimmer in dark', () {
    const surface = AppColors.pieceSurface;
    final light = surface.color.computeLuminance();
    final dark = surface.darkColor.computeLuminance();
    expect(dark, greaterThan(0.5), reason: 'still off-white in dark mode');
    expect(dark, lessThan(light));
    expect(surface.darkColor.toARGB32(), _offWhiteOrOffBlack);
  });

  double contrast(Color a, Color b) {
    final (hi, lo) = (a.computeLuminance(), b.computeLuminance());
    return hi > lo ? (hi + 0.05) / (lo + 0.05) : (lo + 0.05) / (hi + 0.05);
  }

  test('the warning mark stands out on every surface it sits on', () {
    const warning = AppColors.warning;
    for (final surface in [
      AppColors.pageBackground,
      AppColors.cardBackground,
      AppColors.raisedBackground,
    ]) {
      expect(contrast(warning.color, surface.color), greaterThanOrEqualTo(3));
      expect(
        contrast(warning.darkColor, surface.darkColor),
        greaterThanOrEqualTo(3),
      );
    }
    // Piece tiles stay off-white in dark mode, where the mark keeps its light-mode amber.
    for (final piece in [
      AppColors.pieceSurface.color,
      AppColors.pieceSurface.darkColor,
    ]) {
      expect(contrast(warning.color, piece), greaterThanOrEqualTo(3));
    }
  });

  test('filled buttons keep readable labels in both modes', () {
    for (final (fill, ink) in [
      (AppColors.accentFill, AppColors.onAccentFill),
      (AppColors.destructiveFill, AppColors.onDestructiveFill),
    ]) {
      expect(contrast(fill.color, ink.color), greaterThanOrEqualTo(4.5));
      expect(
        contrast(fill.darkColor, ink.darkColor),
        greaterThanOrEqualTo(4.5),
      );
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
