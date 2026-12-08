import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:outfit_app/app/shell/app_tabs.dart';
import 'package:outfit_app/app/shell/tab_shell.dart';
import 'package:outfit_app/features/wardrobe/add_piece/add_piece_screen.dart';
import 'package:outfit_app/features/wardrobe/piece_detail_screen.dart';
import 'package:outfit_app/platform/photo_source.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigator = GlobalKey<NavigatorState>(debugLabel: 'root');
  final router = GoRouter(
    navigatorKey: rootNavigator,
    initialLocation: AppRoutes.outfits,
    routes: [
      // One branch per tab, each with its own stack; preloaded so swipes reveal real pages.
      StatefulShellRoute(
        builder: (context, state, shell) => shell,
        navigatorContainerBuilder: (context, shell, children) =>
            TabShell(navigationShell: shell, children: children),
        branches: [
          for (final tab in appTabs)
            StatefulShellBranch(
              preload: true,
              routes: [
                GoRoute(
                  path: tab.path,
                  builder: (context, state) => tab.builder(context),
                ),
              ],
            ),
        ],
      ),
      // Root routes cover the tab bar, so their back swipe never fights a tab swipe.
      GoRoute(
        path: AppRoutes.add,
        parentNavigatorKey: rootNavigator,
        redirect: (context, state) =>
            state.extra is PickedPhoto ? null : AppRoutes.wardrobe,
        pageBuilder: (context, state) => CupertinoPage(
          key: state.pageKey,
          fullscreenDialog: true,
          child: AddPieceScreen(photo: state.extra! as PickedPhoto),
        ),
      ),
      GoRoute(
        path: AppRoutes.pieceTemplate,
        parentNavigatorKey: rootNavigator,
        pageBuilder: (context, state) => CupertinoPage(
          key: state.pageKey,
          child: PieceDetailScreen(id: state.pathParameters['id']!),
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
