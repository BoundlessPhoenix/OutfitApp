import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:outfit_app/app/widgets/empty_state.dart';
import 'package:outfit_app/app/widgets/tab_page.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const TabPage(
      title: 'Saved',
      slivers: [
        EmptyStateSliver(
          icon: CupertinoIcons.heart,
          title: 'No saved outfits yet',
          message: 'Swipe right on an outfit you like to keep it here.',
        ),
      ],
    );
  }
}
