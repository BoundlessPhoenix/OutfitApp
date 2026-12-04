import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';

/// Bottom tab bar around the go_router branches; content scrolls behind the translucent bar.
class TabShell extends StatelessWidget {
  const TabShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onTap(int index) {
    // Tapping the current tab returns to its root, as on iOS.
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabBar = CupertinoTabBar(
      currentIndex: navigationShell.currentIndex,
      onTap: _onTap,
      items: [
        for (final tab in appTabs)
          BottomNavigationBarItem(
            icon: Icon(tab.icon),
            activeIcon: Icon(tab.activeIcon),
            label: tab.label,
          ),
      ],
    );
    final media = MediaQuery.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        MediaQuery(
          data: media.copyWith(
            padding: media.padding.copyWith(
              bottom: tabBar.preferredSize.height + media.padding.bottom,
            ),
          ),
          child: navigationShell,
        ),
        MediaQuery.withNoTextScaling(
          child: Align(alignment: Alignment.bottomCenter, child: tabBar),
        ),
      ],
    );
  }
}
