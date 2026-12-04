import 'package:cupertino_ui/cupertino_ui.dart';

/// App-wide theme; brightness comes from the in-app light/dark toggle.
abstract final class AppTheme {
  static CupertinoThemeData of(Brightness brightness) =>
      CupertinoThemeData(brightness: brightness);
}

abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

abstract final class AppRadius {
  static const double card = 16;
  static const double tile = 12;
  static const double chip = 999;
}

/// Semantic colours; all adapt to light and dark mode.
abstract final class AppColors {
  static const CupertinoDynamicColor pageBackground =
      CupertinoColors.systemGroupedBackground;
  static const CupertinoDynamicColor cardBackground =
      CupertinoColors.secondarySystemGroupedBackground;
  static const CupertinoDynamicColor artTile =
      CupertinoColors.tertiarySystemFill;
  static const CupertinoDynamicColor chipBackground =
      CupertinoColors.secondarySystemFill;
  static const CupertinoDynamicColor primaryText = CupertinoColors.label;
  static const CupertinoDynamicColor secondaryText =
      CupertinoColors.secondaryLabel;
  static const CupertinoDynamicColor separator = CupertinoColors.separator;
  static const CupertinoDynamicColor saved = CupertinoColors.systemPink;

  /// Silhouette outline, so white and pale pieces stay visible.
  static const CupertinoDynamicColor artOutline =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x40000000),
        darkColor: Color(0x59FFFFFF),
      );

  /// Seams and buttons drawn on top of a piece's fabric colour.
  static const Color artDetailOnDark = Color(0x4DFFFFFF);
  static const Color artDetailOnLight = Color(0x33000000);
}

/// iOS text styles (Dynamic Type names), built on the theme's system font.
abstract final class AppText {
  static TextStyle body(BuildContext context) =>
      CupertinoTheme.of(context).textTheme.textStyle;

  static TextStyle headline(BuildContext context) =>
      body(context).copyWith(fontWeight: FontWeight.w600);

  static TextStyle subheadline(BuildContext context) =>
      body(context).copyWith(fontSize: 15, letterSpacing: -0.24);

  static TextStyle footnote(BuildContext context) => body(context).copyWith(
    fontSize: 13,
    letterSpacing: -0.08,
    color: AppColors.secondaryText.resolveFrom(context),
  );

  static TextStyle title3(BuildContext context) => body(context)
      .copyWith(fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: 0.38);
}

abstract final class AppSizes {
  static const double minTapTarget = 44;
  static const double pieceArtWidth = 112;
  static const double emptyStateIcon = 56;
  static const double chipHeight = 36;
  static const double stackButtonsTextScale = 1.3;
}

// --- Shell: theme toggle, tab swiping, tab icons ---

abstract final class AppMotion {
  static const Duration tabSwitch = Duration(milliseconds: 320);
  static const Duration themeToggle = Duration(milliseconds: 380);
}

/// The light/dark pill. Fixed scene colours: the pill looks the same in both modes.
abstract final class AppThemeToggle {
  static const double width = 68;
  static const double height = 36;
  static const double knobInset = 3;

  static const Color sky = Color(0xFF63B8F2);
  static const Color night = Color(0xFF1B2547);
  static const Color nightBorder = Color(0x33FFFFFF);
  static const Color sun = Color(0xFFFFC53D);
  static const Color sunGlow = Color(0x59FFFFFF);
  static const Color moon = Color(0xFFE9ECF5);
  static const Color crater = Color(0x1F1B2547);
  static const Color star = Color(0xFFFFFFFF);
  static const Color cloud = Color(0xE6FFFFFF);
}
