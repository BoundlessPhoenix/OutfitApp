import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/router.dart';
import 'package:outfit_app/app/theme.dart';

/// Root widget: a Cupertino app driven by the go_router configuration.
class OutfitApp extends ConsumerWidget {
  const OutfitApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CupertinoApp.router(
      title: 'OutfitApp',
      theme: AppTheme.data,
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
