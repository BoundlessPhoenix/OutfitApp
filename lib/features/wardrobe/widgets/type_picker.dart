import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/app_sheet.dart';
import 'package:outfit_app/features/wardrobe/widgets/category_picker.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// The category tiles, then that category's type chips, scrolled into view when the category changes.
class TypePicker extends StatefulWidget {
  const TypePicker({
    super.key,
    required this.category,
    required this.type,
    required this.onCategory,
    required this.onType,
    this.headers = false,
  });

  final ClothingCategory? category;
  final GarmentType? type;

  /// Null disables the tiles and chips.
  final ValueChanged<ClothingCategory>? onCategory;
  final ValueChanged<GarmentType>? onType;

  /// Category and Type headers, for a page rather than a titled sheet.
  final bool headers;

  @override
  State<TypePicker> createState() => _TypePickerState();
}

class _TypePickerState extends State<TypePicker> {
  final _types = GlobalKey();

  /// After layout, once the scroll extent counts the chips.
  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final types = _types.currentContext;
    if (types == null || !mounted) return;
    Scrollable.ensureVisible(
      types,
      duration: AppMotion.reduced(context)
          ? Duration.zero
          : AppWardrobe.typeReveal,
      curve: Curves.easeOutCubic,
    );
  });

  @override
  void didUpdateWidget(TypePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The first category grows the chips in and reveals them at the end.
    if (oldWidget.category != null && widget.category != oldWidget.category) {
      _reveal();
    }
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    final headers = widget.headers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (headers) const _Header('Category'),
        CategoryPicker(selected: category, onSelected: widget.onCategory),
        // Not AnimatedSize: its early intrinsic height would balloon New Piece's photo.
        TweenAnimationBuilder<double>(
          tween: Tween(end: category == null ? 0 : 1),
          duration: AppMotion.reduced(context)
              ? Duration.zero
              : AppWardrobe.typeReveal,
          curve: Curves.easeOutCubic,
          onEnd: _reveal,
          builder: (context, shown, types) => ClipRect(
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: shown,
              child: types,
            ),
          ),
          child: category == null
              ? null
              : Padding(
                  key: _types,
                  padding: EdgeInsets.only(
                    top: headers ? AppSpacing.lg : AppSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (headers) const _Header('Type'),
                      _TypeChips(
                        category: category,
                        selected: widget.type,
                        onSelected: widget.onType,
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        header: true,
        child: Text(text, style: AppText.headline(context)),
      ),
    );
  }
}

/// A category's types in table order, Other last.
class _TypeChips extends StatelessWidget {
  const _TypeChips({
    required this.category,
    required this.selected,
    required this.onSelected,
  });

  final ClothingCategory category;
  final GarmentType? selected;
  final ValueChanged<GarmentType>? onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Type',
      explicitChildNodes: true,
      child: Wrap(
        spacing: AppSpacing.sm,
        children: [
          for (final type in GarmentType.of(category))
            _TypeChip(
              type: type,
              selected: type == selected,
              onSelected: onSelected,
            ),
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.type,
    required this.selected,
    required this.onSelected,
  });

  final GarmentType type;
  final bool selected;
  final ValueChanged<GarmentType>? onSelected;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent.resolveFrom(context);
    final onTap = onSelected == null ? null : () => onSelected!(type);
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      enabled: onTap != null,
      label: type.label,
      excludeSemantics: true,
      onTap: onTap,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(AppSizes.minTapTarget),
        onPressed: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSizes.chipHeight),
          // Keeps rows apart once large text makes chips taller than the tap target.
          margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: (selected ? AppColors.accentTint : AppColors.chipBackground)
                .resolveFrom(context),
            borderRadius: BorderRadius.circular(AppRadius.chip),
            // Same width unselected, so selecting never reflows the row; the border is the non-colour cue.
            border: Border.all(
              color: selected ? accent : accent.withValues(alpha: 0),
              width: AppSheet.selectedBorder,
            ),
          ),
          child: Text(
            type.label,
            style: AppText.subheadline(context).copyWith(
              color: selected
                  ? accent
                  : AppColors.primaryText.resolveFrom(context),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// The tiles and chips in a sheet, open on [category]; returns the type tapped, or null if closed.
Future<GarmentType?> showTypeSheet(
  BuildContext context, {
  required ClothingCategory category,
  required GarmentType? selected,
}) => showAppSheet<GarmentType>(
  context,
  builder: (context) => _TypeSheet(category: category, selected: selected),
);

class _TypeSheet extends StatefulWidget {
  const _TypeSheet({required this.category, required this.selected});

  final ClothingCategory category;
  final GarmentType? selected;

  @override
  State<_TypeSheet> createState() => _TypeSheetState();
}

class _TypeSheetState extends State<_TypeSheet> {
  // Another tile only swaps the chips: nothing changes until a chip is tapped.
  late var _category = widget.category;

  @override
  Widget build(BuildContext context) {
    return AppSheetFrame(
      title: 'Type',
      child: TypePicker(
        category: _category,
        type: widget.selected,
        onCategory: (category) {
          HapticFeedback.selectionClick();
          setState(() => _category = category);
        },
        onType: (type) {
          HapticFeedback.selectionClick();
          closeAppSheet(context, type);
        },
      ),
    );
  }
}
