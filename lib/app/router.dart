import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/shell/tab_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.outfits,
    routes: [
      // One branch per tab, so each tab keeps its own navigation stack.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => TabShell(navigationShell: shell),
        branches: [
          for (final tab in appTabs)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: tab.path,
                  builder: (context, state) => tab.builder(context),
                ),
              ],
            ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
