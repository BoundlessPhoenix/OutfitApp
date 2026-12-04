import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/features/outfits/outfits_screen.dart';
import 'package:outfit_app/features/saved/saved_screen.dart';
import 'package:outfit_app/features/settings/settings_screen.dart';
import 'package:outfit_app/features/wardrobe/wardrobe_screen.dart';

abstract final class AppRoutes {
  static const outfits = '/';
  static const wardrobe = '/wardrobe';
  static const saved = '/saved';
  static const settings = '/settings';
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
  final IconData icon;
  final IconData activeIcon;
  final String path;
  final WidgetBuilder builder;
}

/// Bottom tabs, in display order. Reorder, rename or add tabs here.
final appTabs = <AppTab>[
  AppTab(
    label: 'Outfits',
    icon: CupertinoIcons.sparkles,
    activeIcon: CupertinoIcons.sparkles,
    path: AppRoutes.outfits,
    builder: (_) => const OutfitsScreen(),
  ),
  AppTab(
    label: 'Wardrobe',
    icon: CupertinoIcons.square_grid_2x2,
    activeIcon: CupertinoIcons.square_grid_2x2_fill,
    path: AppRoutes.wardrobe,
    builder: (_) => const WardrobeScreen(),
  ),
  AppTab(
    label: 'Saved',
    icon: CupertinoIcons.heart,
    activeIcon: CupertinoIcons.heart_fill,
    path: AppRoutes.saved,
    builder: (_) => const SavedScreen(),
  ),
  AppTab(
    label: 'Settings',
    icon: CupertinoIcons.gear_alt,
    activeIcon: CupertinoIcons.gear_alt_fill,
    path: AppRoutes.settings,
    builder: (_) => const SettingsScreen(),
  ),
];
