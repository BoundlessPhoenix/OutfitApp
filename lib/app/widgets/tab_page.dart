import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/hold_safe_scroll_controller.dart';
import 'package:outfit_app/app/theme.dart';

/// A tab's root page: large collapsing title above scrolling content.
class TabPage extends StatefulWidget {
  const TabPage({
    super.key,
    required this.title,
    required this.slivers,
    this.trailing,
  });

  final String title;
  final List<Widget> slivers;
  final Widget? trailing;

  @override
  State<TabPage> createState() => _TabPageState();
}

class _TabPageState extends State<TabPage> {
  final _scroll = HoldSafeScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Primary, so a status-bar tap still scrolls to the top on iOS.
    return PrimaryScrollController(
      controller: _scroll,
      child: CupertinoPageScaffold(
        backgroundColor: AppColors.pageBackground,
        child: CustomScrollView(
          primary: true,
          slivers: [
            CupertinoSliverNavigationBar(
              largeTitle: Text(widget.title),
              trailing: widget.trailing,
              border: Border(
                bottom: BorderSide(
                  color: AppColors.separator.resolveFrom(context),
                  width: 0,
                ),
              ),
            ),
            ...widget.slivers,
          ],
        ),
      ),
    );
  }
}
