import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/shell/tshirt_icon.dart';
import 'package:outfit_app/features/outfits/outfits_screen.dart';
import 'package:outfit_app/features/saved/saved_screen.dart';
import 'package:outfit_app/features/settings/settings_screen.dart';
import 'package:outfit_app/features/wardrobe/wardrobe_screen.dart';

abstract final class AppRoutes {
  static const outfits = '/';
  static const wardrobe = '/wardrobe';
  static const saved = '/saved';
  static const settings = '/settings';

  /// New Piece, over the tab bar.
  static const add = '/add';
  static const pieceTemplate = '/piece/:id';
  static String piece(String id) => '/piece/$id';
  static const savedOutfitTemplate = '/saved-outfit/:id';
  static String savedOutfit(String id) => '/saved-outfit/$id';
}

class AppTab {
  const AppTab({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.path,
    required this.builder,
  });

  final String label;
  final Widget icon;
  final Widget activeIcon;
  final String path;
  final WidgetBuilder builder;
}

/// Bottom tabs, in display order. Reorder, rename or add tabs here.
final appTabs = <AppTab>[
  AppTab(
    label: 'Outfits',
    icon: const TshirtIcon(),
    activeIcon: const TshirtIcon(filled: true),
    path: AppRoutes.outfits,
    builder: (_) => const OutfitsScreen(),
  ),
  AppTab(
    label: 'Wardrobe',
    icon: const Icon(CupertinoIcons.square_grid_2x2),
    activeIcon: const Icon(CupertinoIcons.square_grid_2x2_fill),
    path: AppRoutes.wardrobe,
    builder: (_) => const WardrobeScreen(),
  ),
  AppTab(
    label: 'Saved',
    icon: const Icon(CupertinoIcons.heart),
    activeIcon: const Icon(CupertinoIcons.heart_fill),
    path: AppRoutes.saved,
    builder: (_) => const SavedScreen(),
  ),
  AppTab(
    label: 'Settings',
    icon: const Icon(CupertinoIcons.gear_alt),
    activeIcon: const Icon(CupertinoIcons.gear_alt_fill),
    path: AppRoutes.settings,
    builder: (_) => const SettingsScreen(),
  ),
];
