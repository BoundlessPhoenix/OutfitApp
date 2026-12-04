import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/app_brightness.dart';
import 'package:outfit_app/app/app_scroll_behavior.dart';
import 'package:outfit_app/app/app_shortcuts.dart';
import 'package:outfit_app/app/router.dart';
import 'package:outfit_app/app/theme.dart';

class OutfitApp extends ConsumerWidget {
  const OutfitApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CupertinoApp.router(
      title: 'OutfitApp',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.of(ref.watch(appBrightnessProvider)),
      shortcuts: appShortcuts(),
      scrollBehavior: const AppScrollBehavior(),
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
