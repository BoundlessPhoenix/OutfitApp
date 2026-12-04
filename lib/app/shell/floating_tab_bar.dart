import 'dart:math' as math;
import 'dart:ui' show ImageFilter, SemanticsRole;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/theme.dart';

/// Blurred capsule tab bar floating above the home indicator; its highlight follows the page swipe.
class FloatingTabBar extends StatelessWidget {
  const FloatingTabBar({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.pages,
    required this.onTap,
  });

  final List<AppTab> tabs;
  final int currentIndex;

  /// The tab pages; the highlight slides with their scroll position.
  final PageController pages;
  final ValueChanged<int> onTap;

  /// Gap between the bar and the bottom of the screen.
  static double bottomGap(EdgeInsets padding) => math.max(
    padding.bottom - AppTabBar.homeIndicatorOverlap,
    AppTabBar.minBottomGap,
  );

  /// Bottom inset that keeps content clear of the bar.
  static double contentInset(EdgeInsets padding) =>
      bottomGap(padding) + AppTabBar.height + AppTabBar.contentGap;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final reduced = AppMotion.reduced(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTabBar.sideInset + padding.left,
        0,
        AppTabBar.sideInset + padding.right,
        bottomGap(padding),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadow.resolveFrom(context),
              blurRadius: AppTabBar.shadowBlur,
              offset: const Offset(0, AppTabBar.shadowOffset),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: AppTabBar.blur,
              sigmaY: AppTabBar.blur,
            ),
            child: Container(
              height: AppTabBar.height,
              padding: const EdgeInsets.all(AppTabBar.highlightInset),
              decoration: BoxDecoration(
                color: AppColors.tabBarFill.resolveFrom(context),
                borderRadius: BorderRadius.circular(AppRadius.chip),
                border: Border.all(
                  color: AppColors.tabBarBorder.resolveFrom(context),
                  width: 0.5,
                ),
              ),
              child: AnimatedBuilder(
                animation: pages,
                builder: (context, _) => _buildItems(
                  context,
                  // Under Reduce Motion the highlight jumps between tabs.
                  reduced ? currentIndex.toDouble() : _pagePosition(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  double _pagePosition() {
    final page = pages.hasClients ? pages.page : null;
    return (page ?? currentIndex.toDouble()).clamp(0, tabs.length - 1);
  }

  Widget _buildItems(BuildContext context, double page) {
    final localizations = CupertinoLocalizations.of(context);
    final accent = AppColors.accent.resolveFrom(context);
    final inactive = AppColors.secondaryText.resolveFrom(context);
    final nearest = page.round();
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth / tabs.length;
        return Semantics(
          role: SemanticsRole.tabBar,
          explicitChildNodes: true,
          child: Stack(
            children: [
              Positioned(
                left: page * itemWidth,
                width: itemWidth,
                top: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.accentTint.resolveFrom(context),
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: _TabItem(
                        tab: tabs[i],
                        active: i == nearest,
                        selected: i == currentIndex,
                        color: Color.lerp(
                          inactive,
                          accent,
                          (1 - (page - i).abs()).clamp(0.0, 1.0),
                        )!,
                        hint: localizations.tabSemanticsLabel(
                          tabIndex: i + 1,
                          tabCount: tabs.length,
                        ),
                        onTap: () => onTap(i),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.tab,
    required this.active,
    required this.selected,
    required this.color,
    required this.hint,
    required this.onTap,
  });

  final AppTab tab;

  /// Nearest to the current page: shows the filled icon.
  final bool active;

  /// The router's tab, for VoiceOver.
  final bool selected;
  final Color color;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      role: SemanticsRole.tab,
      selected: selected,
      button: true,
      label: tab.label,
      hint: hint,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: IconTheme.merge(
          data: IconThemeData(color: color, size: AppIconSize.standard),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              active ? tab.activeIcon : tab.icon,
              const SizedBox(height: AppTabBar.labelGap),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.tabLabel(context).copyWith(
                  color: color,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
