import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_shell.dart';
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
import '../database/daos/media_library_dao.dart';
import '../theme/app_motion.dart';
import 'app_routes.dart';

CustomTransitionPage<T> _fadeSlidePage<T>({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: AppMotion.medium,
    reverseTransitionDuration: AppMotion.fast,
    transitionsBuilder: (context, animation, _, pageChild) {
      if (MediaQuery.disableAnimationsOf(context)) return pageChild;
      final curved = CurvedAnimation(parent: animation, curve: AppMotion.standard);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(curved),
          child: pageChild,
        ),
      );
    },
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      StatefulShellRoute.indexedStack(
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
        pageBuilder: (_, state) => _fadeSlidePage<void>(
          state: state,
          child: const GlobalSearchScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.photoViewer,
        pageBuilder: (_, state) {
          final extra = state.extra;
          if (extra is IndexedMediaItem) {
            return _fadeSlidePage<void>(
              state: state,
              child: PhotoViewerScreen(item: extra),
            );
          }
          return _fadeSlidePage<void>(
            state: state,
            child: const Scaffold(body: Center(child: Text('No image selected.'))),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.settings,
        pageBuilder: (_, state) => _fadeSlidePage<void>(
          state: state,
          child: const SettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsPermissions,
        pageBuilder: (_, state) => _fadeSlidePage<void>(
          state: state,
          child: const PermissionsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsColorOs,
        pageBuilder: (_, state) => _fadeSlidePage<void>(
          state: state,
          child: const ColorOsGuidanceScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsLibrary,
        pageBuilder: (_, state) => _fadeSlidePage<void>(
          state: state,
          child: const LibrarySettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsCloud,
        pageBuilder: (_, state) => _fadeSlidePage<void>(
          state: state,
          child: const CloudSettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsStorage,
        pageBuilder: (_, state) => _fadeSlidePage<void>(
          state: state,
          child: const StorageSettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsDuplicates,
        pageBuilder: (_, state) => _fadeSlidePage<void>(
          state: state,
          child: const DuplicatesScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsDiagnostics,
        pageBuilder: (_, state) => _fadeSlidePage<void>(
          state: state,
          child: const DeviceDiagnosticsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsAbout,
        pageBuilder: (_, state) => _fadeSlidePage<void>(
          state: state,
          child: const AboutSettingsScreen(),
        ),
      ),
    ],
  );
});
