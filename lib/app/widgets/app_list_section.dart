import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

/// Inset-grouped list section on the app's own surfaces, for rows without leading icons.
class AppListSection extends StatelessWidget {
  const AppListSection({
    super.key,
    this.header,
    required this.children,
    this.footer,
    this.margin,
  });

  final String? header;

  /// Null keeps the iOS inset; pass one to line up with other cards.
  final EdgeInsetsGeometry? margin;
  final Widget? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final header = this.header;
    return CupertinoListSection.insetGrouped(
      header: header == null ? null : Text(header),
      footer: footer,
      margin: margin,
      // Separators start under the titles, which CupertinoListTile insets by 20.
      dividerMargin: 20,
      additionalDividerMargin: 0,
      backgroundColor: AppColors.pageBackground.resolveFrom(context),
      separatorColor: AppColors.separator.resolveFrom(context),
      decoration: BoxDecoration(
        color: AppColors.cardBackground.resolveFrom(context),
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      children: children,
    );
  }
}

/// A red row for an action that can't be undone.
class AppDestructiveRow extends StatelessWidget {
  const AppDestructiveRow({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: CupertinoListTile(
        backgroundColorActivated: AppColors.chipBackground,
        title: Text(
          label,
          style: TextStyle(color: AppColors.destructive.resolveFrom(context)),
        ),
        onTap: onTap,
      ),
    );
  }
}

/// A row's right-hand value; capped so large text truncates instead of overflowing.
class AppListValue extends StatelessWidget {
  const AppListValue(this.text, {super.key, this.widthShare = 0.4});

  final String text;

  /// The most of the screen's width the value may take.
  final double widthShare;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * widthShare,
      ),
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: AppColors.secondaryText.resolveFrom(context)),
      ),
    );
  }
}
