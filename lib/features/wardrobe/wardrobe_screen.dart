import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/widgets/empty_state.dart';
import 'package:outfit_app/app/widgets/tab_page.dart';

/// Placeholder: adding pieces arrives in a later step.
class WardrobeScreen extends StatelessWidget {
  const WardrobeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TabPage(
      title: 'Wardrobe',
      trailing: Semantics(
        label: 'Add a piece',
        button: true,
        excludeSemantics: true,
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () {},
          child: const Icon(CupertinoIcons.add),
        ),
      ),
      slivers: [
        EmptyStateSliver(
          icon: CupertinoIcons.square_grid_2x2,
          title: 'Your wardrobe is empty',
          message: 'Add a few pieces and we\'ll start pairing them.',
          action: CupertinoButton.filled(
            onPressed: () {},
            child: const Text('Add a piece'),
          ),
        ),
      ],
    );
  }
}
