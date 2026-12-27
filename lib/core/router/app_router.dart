import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_shell.dart';
import '../../app/tab_switcher.dart';
import '../../features/audio/presentation/music_screen.dart';
import '../../features/file_manager/presentation/browse_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/photos/presentation/photo_viewer_screen.dart';
import '../../features/photos/presentation/photos_screen.dart';
import '../../features/search/presentation/global_search_screen.dart';
import '../../features/settings/presentation/permissions_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/settings_subscreens.dart';
import '../../features/videos/presentation/videos_screen.dart';
import '../theme/app_motion.dart';
import 'app_routes.dart';

/// A photo grows out of its thumbnail, so the page around it only fades.
CustomTransitionPage<void> _fadePage({required GoRouterState state, required Widget child}) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: AppMotion.medium,
      reverseTransitionDuration: AppMotion.medium,
      transitionsBuilder: (context, animation, _, pageChild) =>
          MediaQuery.disableAnimationsOf(context)
              ? pageChild
              : FadeTransition(
                  opacity: animation.drive(CurveTween(curve: AppMotion.standard)),
                  child: pageChild,
                ),
    );

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      StatefulShellRoute(
        navigatorContainerBuilder: (_, navigationShell, children) =>
            TabSwitcher(index: navigationShell.currentIndex, children: children),
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: AppRoutes.home, builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: AppRoutes.videos, builder: (_, _) => const VideosScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: AppRoutes.audio, builder: (_, _) => const MusicScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: AppRoutes.photos, builder: (_, _) => const PhotosScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: AppRoutes.browse, builder: (_, _) => const BrowseScreen()),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.search,
        builder: (_, _) => const GlobalSearchScreen(),
      ),
      GoRoute(
        path: AppRoutes.photoViewer,
        pageBuilder: (_, state) {
          final extra = state.extra;
          if (extra is PhotoViewerArgs && extra.items.isNotEmpty) {
            return _fadePage(
              state: state,
              child: PhotoViewerScreen(args: extra),
            );
          }
          return _fadePage(
            state: state,
            child: const Scaffold(body: Center(child: Text('This photo is no longer available.'))),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (_, _) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.settingsPermissions,
        builder: (_, _) => const PermissionsScreen(),
      ),
      GoRoute(
        path: AppRoutes.settingsColorOs,
        builder: (_, _) => const ColorOsGuidanceScreen(),
      ),
      GoRoute(
        path: AppRoutes.settingsLibrary,
        builder: (_, _) => const LibrarySettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.settingsCloud,
        builder: (_, _) => const CloudSettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.settingsStorage,
        builder: (_, _) => const StorageSettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.settingsDuplicates,
        builder: (_, _) => const DuplicatesScreen(),
      ),
      GoRoute(
        path: AppRoutes.settingsDiagnostics,
        builder: (_, _) => const DeviceDiagnosticsScreen(),
      ),
      GoRoute(
        path: AppRoutes.settingsAbout,
        builder: (_, _) => const AboutSettingsScreen(),
      ),
    ],
  );
});
