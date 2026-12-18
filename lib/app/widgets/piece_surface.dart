import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

/// The off-white card clothes sit on in both modes; what's on it uses light-mode colours.
class PieceSurface extends StatelessWidget {
  const PieceSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = AppRadius.card,
    this.raised = false,
    this.width,
    this.height,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Adds the card shadow, for a surface that floats over the page.
  final bool raised;
  final double? width;
  final double? height;

  /// Light-mode colours for [child], so labels and outlines read on the light surface.
  static Widget lightContent(Widget child) => CupertinoTheme(
    data: AppTheme.of(Brightness.light),
    child: Builder(
      builder: (context) => DefaultTextStyle(
        style: CupertinoTheme.of(context).textTheme.textStyle,
        child: child,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.pieceSurface.resolveFrom(context),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: raised
            ? [
                BoxShadow(
                  color: AppColors.shadow.resolveFrom(context),
                  blurRadius: AppSpacing.lg,
                  offset: const Offset(0, AppSpacing.xs),
                ),
              ]
            : null,
      ),
      child: lightContent(child),
    );
  }
}
