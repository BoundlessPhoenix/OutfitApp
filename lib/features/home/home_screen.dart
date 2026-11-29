import 'package:cupertino_ui/cupertino_ui.dart';

/// Placeholder home screen shown until the first feature lands.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text('OutfitApp')),
      child: SafeArea(child: Center(child: Text('Nothing here yet.'))),
    );
  }
}
