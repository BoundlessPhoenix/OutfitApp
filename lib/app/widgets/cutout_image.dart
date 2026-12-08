import 'dart:ui' show ImageFilter;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';

/// A cutout with a soft halo traced from its own outline, so pale pieces show on pale cards.
class CutoutImage extends StatelessWidget {
  const CutoutImage({super.key, required this.image, this.errorBuilder});

  final ImageProvider<Object> image;
  final ImageErrorWidgetBuilder? errorBuilder;

  @override
  Widget build(BuildContext context) {
    Image picture({ImageErrorWidgetBuilder? onError}) => Image(
      image: image,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      errorBuilder: onError,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(
              sigmaX: AppWardrobe.cutoutHaloBlur,
              sigmaY: AppWardrobe.cutoutHaloBlur,
            ),
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(
                AppColors.cutoutHalo.resolveFrom(context),
                BlendMode.srcIn,
              ),
              child: picture(
                onError: (context, error, stack) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
        picture(onError: errorBuilder),
      ],
    );
  }
}
