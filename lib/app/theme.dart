import 'package:cupertino_ui/cupertino_ui.dart';

/// App-wide theme; brightness comes from the in-app light/dark toggle.
abstract final class AppTheme {
  static CupertinoThemeData of(Brightness brightness) {
    const base = CupertinoTextThemeData();
    TextStyle ink(TextStyle style) =>
        style.copyWith(color: AppColors.primaryText);
    return CupertinoThemeData(
      brightness: brightness,
      primaryColor: AppColors.accent,
      primaryContrastingColor: AppColors.onAccent,
      scaffoldBackgroundColor: AppColors.pageBackground,
      barBackgroundColor: AppColors.barBackground,
      textTheme: CupertinoTextThemeData(
        primaryColor: AppColors.accent,
        textStyle: ink(base.textStyle),
        navTitleTextStyle: ink(base.navTitleTextStyle),
        navLargeTitleTextStyle: ink(base.navLargeTitleTextStyle),
        pickerTextStyle: ink(base.pickerTextStyle),
        dateTimePickerTextStyle: ink(base.dateTimePickerTextStyle),
        tabLabelTextStyle: base.tabLabelTextStyle.copyWith(
          color: AppColors.secondaryText,
        ),
      ),
    );
  }

  /// The hairline under a navigation bar.
  static Border barBorder(BuildContext context) => Border(
    bottom: BorderSide(
      color: AppColors.separator.resolveFrom(context),
      width: 0,
    ),
  );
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
  static const double sheet = 24;
  static const double chip = 999;
}

/// Semantic colours for light and dark. No pure white or black anywhere: off-white and off-black only.
abstract final class AppColors {
  // Base ink and paper the rest are mixed from.
  static const Color _ink = Color(0xFF1F1E1B);
  static const Color _paper = Color(0xFFF1EEE8);

  // Surfaces, lowest to highest: page < card < raised (sheets, tab bar).
  static const CupertinoDynamicColor pageBackground =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFFF4F2EE),
        darkColor: Color(0xFF181715),
      );
  static const CupertinoDynamicColor cardBackground =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFFFBFAF8),
        darkColor: Color(0xFF23221F),
      );
  static const CupertinoDynamicColor raisedBackground =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFFFEFDFB),
        darkColor: Color(0xFF2D2B28),
      );

  static const CupertinoDynamicColor primaryText =
      CupertinoDynamicColor.withBrightness(color: _ink, darkColor: _paper);
  static const CupertinoDynamicColor secondaryText =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFF66625B),
        darkColor: Color(0xFFA39E95),
      );

  /// Teal accent: buttons, selection, the active tab.
  static const CupertinoDynamicColor accent =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFF1F6B68),
        darkColor: Color(0xFF6FC2BC),
      );
  static const CupertinoDynamicColor onAccent =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFFFBFAF8),
        darkColor: Color(0xFF181715),
      );

  /// Filled buttons; a deeper teal in dark mode so it doesn't glare.
  static const CupertinoDynamicColor accentFill =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFF1F6B68),
        darkColor: Color(0xFF27716D),
      );
  static const CupertinoDynamicColor onAccentFill =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFFFBFAF8),
        darkColor: Color(0xFFF1EEE8),
      );
  static const CupertinoDynamicColor accentTint =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x241F6B68),
        darkColor: Color(0x296FC2BC),
      );

  /// Delete and other actions that can't be undone.
  static const CupertinoDynamicColor destructive =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFFB3261E),
        darkColor: Color(0xFFFF8A80),
      );
  static const CupertinoDynamicColor destructiveFill =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFFB3261E),
        darkColor: Color(0xFFA8392F),
      );
  static const CupertinoDynamicColor onDestructiveFill =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFFFBFAF8),
        darkColor: Color(0xFFF1EEE8),
      );

  /// Amber for something the user still needs to do, such as a piece with no type; soft in dark mode.
  static const CupertinoDynamicColor warning =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFFA86400),
        darkColor: Color(0xFFD29A40),
      );

  /// What clothes sit on: off-white in both modes, dimmer in dark so it doesn't glare.
  static const CupertinoDynamicColor pieceSurface =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFFFBFAF8),
        darkColor: Color(0xFFD6D1C8),
      );

  /// Soft shadow traced around a cutout; piece surfaces are light in both modes.
  static const Color cutoutHalo = Color(0x4D1F1E1B);

  /// Labels on disabled buttons.
  static const CupertinoDynamicColor disabledText =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x611F1E1B),
        darkColor: Color(0x61F1EEE8),
      );

  static const CupertinoDynamicColor separator =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x2E1F1E1B),
        darkColor: Color(0x29F1EEE8),
      );
  static const CupertinoDynamicColor chipBackground =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x121F1E1B),
        darkColor: Color(0x1AF1EEE8),
      );
  static const CupertinoDynamicColor artTile =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x0D1F1E1B),
        darkColor: Color(0x0FF1EEE8),
      );
  static const CupertinoDynamicColor grabber =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x331F1E1B),
        darkColor: Color(0x40F1EEE8),
      );

  static const CupertinoDynamicColor saved =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFFC2306A),
        darkColor: Color(0xFFF2729C),
      );
  static const CupertinoDynamicColor skip =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xFF4A51BE),
        darkColor: Color(0xFF9EA3F5),
      );

  /// Full-strength page wash behind a card swiped all the way to save or skip.
  static const CupertinoDynamicColor saveWash =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x29C2306A),
        darkColor: Color(0x38F2729C),
      );
  static const CupertinoDynamicColor skipWash =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x294A51BE),
        darkColor: Color(0x389EA3F5),
      );

  /// Translucent bars that blur the content scrolling under them.
  static const CupertinoDynamicColor barBackground =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xF0F4F2EE),
        darkColor: Color(0xF0181715),
      );
  static const CupertinoDynamicColor tabBarFill =
      CupertinoDynamicColor.withBrightness(
        color: Color(0xD9FEFDFB),
        darkColor: Color(0xD92D2B28),
      );
  static const CupertinoDynamicColor tabBarBorder =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x141F1E1B),
        darkColor: Color(0x1FF1EEE8),
      );

  static const CupertinoDynamicColor shadow =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x1F1F1E1B),
        darkColor: Color(0x660E0D0C),
      );
  static const CupertinoDynamicColor scrim =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x401F1E1B),
        darkColor: Color(0x990E0D0C),
      );

  /// Silhouette outline, so pale and dark pieces stay visible on their tile.
  static const CupertinoDynamicColor artOutline =
      CupertinoDynamicColor.withBrightness(
        color: Color(0x401F1E1B),
        darkColor: Color(0x59F1EEE8),
      );

  /// Seams and buttons drawn on top of a piece's fabric colour.
  static const Color artDetailOnDark = Color(0x4DF1EEE8);
  static const Color artDetailOnLight = Color(0x331F1E1B);

  /// Every token above, for the no-pure-white-or-black guard test.
  static const List<Color> all = [
    pageBackground,
    cardBackground,
    raisedBackground,
    primaryText,
    secondaryText,
    accent,
    onAccent,
    accentTint,
    destructive,
    accentFill,
    onAccentFill,
    destructiveFill,
    onDestructiveFill,
    warning,
    pieceSurface,
    cutoutHalo,
    disabledText,
    separator,
    chipBackground,
    artTile,
    grabber,
    saved,
    skip,
    saveWash,
    skipWash,
    barBackground,
    tabBarFill,
    tabBarBorder,
    shadow,
    scrim,
    artOutline,
    artDetailOnDark,
    artDetailOnLight,
  ];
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

  static TextStyle title1(BuildContext context) => body(context)
      .copyWith(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: 0.36);

  static TextStyle tabLabel(BuildContext context) => body(context)
      .copyWith(fontSize: 10, fontWeight: FontWeight.w500, letterSpacing: 0.1);
}

abstract final class AppSizes {
  static const double minTapTarget = 44;
  static const double emptyStateIcon = 56;
  static const double chipHeight = 36;
}

// ---- Wardrobe: grid, add flow, piece detail ----

abstract final class AppWardrobe {
  static const int gridColumns = 3;

  /// Space above and below the line between two categories in the grid.
  static const double groupGap = AppSpacing.lg;
  static const double groupDivider = 1;

  /// Fewer, wider tiles once text is this large, so labels still fit.
  static const int largeTextGridColumns = 2;
  static const double largeTextScale = 1.6;

  /// The photo shrinks to this before the New Piece screen starts scrolling.
  static const double previewMinHeight = 200;
  static const double promptIcon = 40;
  static const double categoryTileMinHeight = 76;
  static const double categoryArt = 36;
  static const int categoryColumns = 3;

  /// Category tiles go two to a row above this text scale, one above [AppSheet.oneColumnTextScale].
  static const double categoryTwoColumnScale = 1.2;

  /// Share of the screen height the detail photo may take.
  static const double detailImageFraction = 0.5;
  static const Duration previewSwap = Duration(milliseconds: 220);
  static const double cutoutHaloBlur = 3;

  /// Type chips opening under the category tiles, and the scroll that brings them into view.
  static const Duration typeReveal = Duration(milliseconds: 260);

  /// Ring in the colour behind the warning mark, so it stands clear of an icon or photo.
  static const double warningRing = 1.5;
}

/// Icon sizes before text scaling.
abstract final class AppIconSize {
  static const double chevron = 14;
  static const double inline = 16;
  static const double tick = 18;
  static const double standard = 24;
  static const double tile = 26;
  static const double wash = 48;
}

// ---- Outfit swipe card ----

abstract final class AppOutfitCard {
  /// Free space beside the card: a full tap target each side, so tab swipes start there.
  static const double sideMargin = 44;
  static const double verticalMargin = AppSpacing.lg;

  /// Share of the card width a drag must pass to save or skip.
  static const double commitFraction = 0.28;
  static const double flingVelocity = 700;
  static const double maxRotation = 0.16;
  static const double flyOffFraction = 1.4;
  static const double backCardScale = 0.94;
  static const double tileWidthFraction = 0.5;

  /// Largest art height per unit of slot weight, so short outfits don't balloon.
  static const double maxArtUnit = 1.8;

  /// Smallest art height per unit of slot weight; below it the deck scrolls instead.
  static const double minArtUnit = 0.7;
  static const double labelSlide = 24;

  /// First-run hint: the card leans this share of its width right, then left.
  static const double nudgeFraction = 0.12;

  static const Duration labelToggle = Duration(milliseconds: 280);
  static const Duration settle = Duration(milliseconds: 260);
  static const Duration flyOff = Duration(milliseconds: 220);
  static const Duration enter = Duration(milliseconds: 260);
  static const Duration toast = Duration(milliseconds: 1400);
  static const Duration nudgeDelay = Duration(milliseconds: 250);
  static const Duration nudgeLeg = Duration(milliseconds: 350);
  static const Duration nudgeSwing = Duration(milliseconds: 550);
}

// ---- Saved tab ----

abstract final class AppSaved {
  /// A saved outfit's row: pictures this tall, in slots sized so five fit across.
  static const double rowArtHeight = 88;
  static const int rowSlots = 5;

  /// An unsaved card folding out of the list.
  static const Duration leave = Duration(milliseconds: 280);
}

/// The Save / Skip wash behind a swiped card.
abstract final class AppSwipeWash {
  /// Label fades in over the last part of the drag, after the colour.
  static const double labelStart = 0.3;
  static const double maxTextScale = 1.4;
}

// ---- Bottom sheets ----

abstract final class AppSheet {
  static const double grabberWidth = 36;
  static const double grabberHeight = 5;
  static const double tileMinHeight = 88;
  static const double buttonMinHeight = 50;
  static const double selectedBorder = 1.5;
  static const double maxHeightFraction = 0.85;

  /// Drag down past this share of the sheet, or fling, to close it.
  static const double dismissFraction = 0.25;
  static const double dismissVelocity = 700;

  /// Text scale above which tiles stack in one column.
  static const double oneColumnTextScale = 1.6;
  static const Duration open = Duration(milliseconds: 340);
  static const Duration close = Duration(milliseconds: 240);
  static const Duration springBack = Duration(milliseconds: 220);
}

// ---- Floating tab bar ----

abstract final class AppTabBar {
  static const double height = 62;
  static const double sideInset = 20;
  static const double minBottomGap = 12;

  /// Pulled into the home-indicator area so the bar sits low, as on iOS.
  static const double homeIndicatorOverlap = 12;
  static const double highlightInset = 5;
  static const double labelGap = 2;
  static const double blur = 20;
  static const double shadowBlur = 24;
  static const double shadowOffset = 8;

  /// Space between the bar and content above it.
  static const double contentGap = 8;

  /// Cap on a pill flick, so a hard one doesn't overshoot a tab.
  static const double maxFlingVelocity = 2500;

  /// A tab's warning mark, over the top-right corner of its icon.
  static const double warningMark = 13;
  static const Offset warningMarkShift = Offset(7, -5);
}

// ---- Debug details, hidden until Settings' Version row is tapped 7 times ----

abstract final class AppDebug {
  static const int unlockTaps = 7;

  /// Longest pause between unlock taps.
  static const Duration unlockGap = Duration(seconds: 1);
  static const double swatch = 14;
}

// --- Shell: theme toggle, tab swiping, tab icons ---

abstract final class AppMotion {
  /// The tab highlight's hop when a tab tap jumps the page.
  static const Duration tabHighlightHop = Duration(milliseconds: 180);
  static const Duration themeToggle = Duration(milliseconds: 380);

  /// Light/dark crossfade under Reduce Motion: a quick dissolve, no movement.
  static const Duration themeFadeReduced = Duration(milliseconds: 200);
  static const Duration labelFade = Duration(milliseconds: 200);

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
  static const Color nightBorder = Color(0x33F1EEE8);
  static const Color sun = Color(0xFFFFC53D);
  static const Color sunGlow = Color(0x59FBF8F0);
  static const Color moon = Color(0xFFE9ECF5);
  static const Color crater = Color(0x1F1B2547);
  static const Color star = Color(0xFFFBF8F0);
  static const Color cloud = Color(0xE6FBF8F0);
  static const Color knobShadow = Color(0xFF0E0D0C);

  static const List<Color> all = [
    sky,
    night,
    nightBorder,
    sun,
    sunGlow,
    moon,
    crater,
    star,
    cloud,
    knobShadow,
  ];
}
