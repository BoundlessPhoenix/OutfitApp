import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_list_section.dart';
import 'package:outfit_app/domain/clothing_item.dart';
import 'package:outfit_app/features/wardrobe/category_ui.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// Debug only: what the app stores and works out about [item], one plain row each.
class PieceDebugSection extends StatelessWidget {
  const PieceDebugSection({super.key, required this.item, this.margin});

  final ClothingItem item;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final swatch = MediaQuery.textScalerOf(context).scale(AppDebug.swatch);
    return AppListSection(
      header: 'Debug Details',
      margin: margin,
      children: [
        for (final (title, value, color) in pieceDebugRows(item))
          CupertinoListTile(
            title: Text(title),
            additionalInfo: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.sm,
              children: [
                if (color != null)
                  Container(
                    width: swatch,
                    height: swatch,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.separator.resolveFrom(context),
                      ),
                    ),
                  ),
                // Long values ("Smart Casual to Business") only sit beside short titles.
                AppListValue(value, widthShare: 0.6),
              ],
            ),
          ),
      ],
    );
  }
}

/// Each Debug Details row: title, value and the swatch color of a measured color.
List<(String, String, Color?)> pieceDebugRows(ClothingItem item) {
  final type = item.type;
  final analysis = item.analysis;
  final colors = analysis == null ? null : namedColors(analysis);
  String measured(String Function(PieceAnalysis analysis) read) =>
      analysis == null ? 'Not Analyzed Yet' : read(analysis);
  String levels(LevelRange? range, List<String> labels) => switch (range) {
    null => 'Not Set',
    LevelRange(:final min, :final max) when min == max => labels[min],
    LevelRange(:final min, :final max) => '${labels[min]} to ${labels[max]}',
  };

  return [
    ('Category', item.category.label, null),
    ('Type', type?.label ?? 'Not Set', null),
    if (colors == null || colors.isEmpty)
      ('Main Color', analysis == null ? 'Not Analyzed Yet' : 'None', null)
    else
      for (final (i, named) in colors.indexed)
        (
          i == 0 ? 'Main Color' : 'Other Color',
          '${named.name.label} ${(named.color.share / 100).round()}%',
          swatchColor(named.color),
        ),
    ('Pattern', measured((a) => patternOf(a).label), null),
    if (item.category == ClothingCategory.bottom)
      ('Detected Length', measured((a) => bottomShapeOf(a).label), null),
    ('Formality', levels(type?.level, levelLabels), null),
    ('Warmth', levels(type?.warmth, warmthLabels), null),
    ('Color Profile', measured((a) => a.p3 ? 'Display P3' : 'sRGB'), null),
    ('Analysis', measured((_) => 'Version ${item.analysisVersion}'), null),
  ];
}

/// [color] in sRGB, kept between the app's off-black and off-white.
Color swatchColor(MeasuredColor color) {
  final l = color.l / 4096;
  final a = color.a / 4096;
  final b = color.b / 4096;
  final lc = math.pow(l + 0.3963377774 * a + 0.2158037573 * b, 3);
  final mc = math.pow(l - 0.1055613458 * a - 0.0638541728 * b, 3);
  final sc = math.pow(l - 0.0894841775 * a - 1.2914855480 * b, 3);
  final ink = AppColors.primaryText.color;
  final paper = AppColors.primaryText.darkColor;
  double encode(num linear, double low, double high) =>
      (linear <= 0.0031308
              ? 12.92 * linear
              : 1.055 * math.pow(linear, 1 / 2.4) - 0.055)
          .clamp(low, high);
  return Color.from(
    alpha: 1,
    red: encode(
      4.0767416621 * lc - 3.3077115913 * mc + 0.2309699292 * sc,
      ink.r,
      paper.r,
    ),
    green: encode(
      -1.2684380046 * lc + 2.6097574011 * mc - 0.3413193965 * sc,
      ink.g,
      paper.g,
    ),
    blue: encode(
      -0.0041960863 * lc - 0.7034186147 * mc + 1.7076147010 * sc,
      ink.b,
      paper.b,
    ),
  );
}
