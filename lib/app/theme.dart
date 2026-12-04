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
  static const double emptyStateIcon = 56;
  static const double chipHeight = 36;
}

/// Icon sizes before text scaling.
abstract final class AppIconSize {
  static const double chevron = 14;
  static const double inline = 16;
  static const double tick = 18;
  static const double stamp = 20;
  static const double standard = 24;
}

// ---- Outfit swipe card ----

abstract final class AppOutfitCard {
  /// Share of the card width a drag must pass to save or skip.
  static const double commitFraction = 0.28;
  static const double flingVelocity = 700;
  static const double maxRotation = 0.16;
  static const double flyOffFraction = 1.4;
  static const double backCardScale = 0.94;
  static const double tileWidthFraction = 0.5;

  /// Art height per unit of slot weight, clamped so pieces never get tiny or huge.
  static const double minArtUnit = 0.7;
  static const double maxArtUnit = 1.8;
  static const double labelSlide = 24;
  static const double stampBorder = 2.5;
  static const double stampTilt = 0.18;

  static const Duration labelToggle = Duration(milliseconds: 280);
  static const Duration settle = Duration(milliseconds: 260);
  static const Duration flyOff = Duration(milliseconds: 220);
  static const Duration toast = Duration(milliseconds: 1400);

  static const CupertinoDynamicColor shadow =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x1F000000),
        darkColor: Color(0x00000000),
      );
  static const CupertinoDynamicColor skip = CupertinoColors.systemIndigo;
  static const CupertinoDynamicColor toastBackground = CupertinoColors.label;
  static const CupertinoDynamicColor toastText =
      CupertinoColors.systemBackground;
}

// --- Shell: theme toggle, tab swiping, tab icons ---

abstract final class AppMotion {
  static const Duration tabSwitch = Duration(milliseconds: 320);
  static const Duration themeToggle = Duration(milliseconds: 380);

  /// Reduce Motion on iOS, or Android's remove-animations setting.
  static bool reduced(BuildContext context) =>
      MediaQuery.reduceMotionOf(context) ||
      MediaQuery.disableAnimationsOf(context);
}

/// The light/dark pill. Fixed scene colours: the pill looks the same in both modes.
abstract final class AppThemeToggle {
  static const double width = 68;
  static const double height = 36;
  static const double knobInset = 3;
  static const double flingVelocity = 200;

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
