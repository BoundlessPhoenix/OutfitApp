import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/widgets/app_button.dart';

/// Add a Piece in an empty state, in the same soft teal as the wardrobe's Add a Piece tile.
class AddPieceButton extends StatelessWidget {
  const AddPieceButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AppButton(
      label: 'Add a Piece',
      icon: CupertinoIcons.plus,
      kind: AppButtonKind.accentTinted,
      onPressed: onPressed,
    );
  }
}
