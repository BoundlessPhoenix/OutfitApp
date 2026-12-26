import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

/// The amber mark on a piece that needs a type; [ring] is the colour behind it, so it stands clear of an icon or photo.
class WarningMark extends StatelessWidget {
  const WarningMark({super.key, this.size = AppIconSize.inline, this.ring});

  final double size;
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final mark = Icon(
      CupertinoIcons.exclamationmark_circle_fill,
      size: size,
      color: AppColors.warning.resolveFrom(context),
    );
    final ring = this.ring;
    if (ring == null) return mark;
    return DecoratedBox(
      decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
      child: Padding(
        padding: const EdgeInsets.all(AppWardrobe.warningRing),
        child: mark,
      ),
    );
  }
}
