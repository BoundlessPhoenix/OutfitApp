import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/shell/floating_tab_bar.dart';
import 'package:outfit_app/app/theme.dart';

/// Swipeable tab pages under a floating tab bar, kept in sync with go_router's branches.
class TabShell extends StatefulWidget {
  const TabShell({
    super.key,
    required this.navigationShell,
    required this.children,
  });

  final StatefulNavigationShell navigationShell;
  final List<Widget> children;

  @override
  State<TabShell> createState() => _TabShellState();
}

class _TabShellState extends State<TabShell> {
  late final PageController _pages = PageController(
    initialPage: widget.navigationShell.currentIndex,
  );

  // Follows the finger mid-swipe; otherwise equals the router's branch.
  late int _highlighted = widget.navigationShell.currentIndex;
  bool _userSwiping = false;

  int get _branch => widget.navigationShell.currentIndex;

  @override
  void didUpdateWidget(TabShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_userSwiping) return;
    _highlighted = _branch;
    if (!_pages.hasClients || _pages.page == _branch.toDouble()) return;
    if (AppMotion.reduced(context)) {
      _pages.jumpToPage(_branch);
    } else {
      _pages.animateToPage(
        _branch,
        duration: AppMotion.tabSwitch,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _onTap(int index) {
    // Tapping the current tab returns to its root, as on iOS.
    widget.navigationShell.goBranch(index, initialLocation: index == _branch);
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _userSwiping = true;
    } else if (n is ScrollEndNotification) {
      // Any settle counts, including wheel and touchpad scrolls with no drag.
      _userSwiping = false;
      final settled = _pages.page!.round();
      if (settled != _branch) widget.navigationShell.goBranch(settled);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tabBar = FloatingTabBar(
      tabs: appTabs,
      currentIndex: _highlighted,
      pages: _pages,
      onTap: _onTap,
    );
    final media = MediaQuery.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        MediaQuery(
          data: media.copyWith(
            padding: media.padding.copyWith(
              bottom: FloatingTabBar.contentInset(media.padding),
            ),
          ),
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: Actions(
              actions: {ScrollIntent: _PageContentScrollAction(_pages)},
              child: PageView(
                controller: _pages,
                // No bounce past the first or last tab.
                physics: const ClampingScrollPhysics(),
                onPageChanged: (index) {
                  if (_userSwiping) setState(() => _highlighted = index);
                },
                children: [
                  // Offscreen tabs stay alive; keep focus out so arrow keys and Tab can't scroll to them.
                  for (var i = 0; i < widget.children.length; i++)
                    ExcludeFocus(
                      excluding: i != _branch,
                      child: widget.children[i],
                    ),
                ],
              ),
            ),
          ),
        ),
        MediaQuery.withNoTextScaling(
          child: Align(alignment: Alignment.bottomCenter, child: tabBar),
        ),
      ],
    );
  }
}

/// Keyboard scrolling (Page Up/Down, Ctrl+arrows) scrolls page content but never the tab pages.
class _PageContentScrollAction extends ScrollAction {
  _PageContentScrollAction(this.pages);

  final PageController pages;

  @override
  void invoke(ScrollIntent intent, [BuildContext? context]) {
    final scrollable = context == null ? null : Scrollable.maybeOf(context);
    if (pages.hasClients && scrollable?.position == pages.position) return;
    super.invoke(intent, context);
  }
}
