import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/app_brightness.dart';
import 'package:outfit_app/app/app_scroll_behavior.dart';
import 'package:outfit_app/app/app_shortcuts.dart';
import 'package:outfit_app/app/router.dart';
import 'package:outfit_app/app/theme.dart';
import 'package:outfit_app/app/widgets/theme_crossfade.dart';

class OutfitApp extends ConsumerWidget {
  const OutfitApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return ThemeCrossfade(
      brightness: ref.watch(appBrightnessProvider),
      builder: (context, brightness) => CupertinoApp.router(
        title: 'OutfitApp',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.of(brightness),
        shortcuts: appShortcuts(),
        scrollBehavior: const AppScrollBehavior(),
        routerConfig: router,
      ),
    );
  }
}
