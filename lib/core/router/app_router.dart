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
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/settings_subscreens.dart';
import '../../features/videos/presentation/videos_screen.dart';
import '../../shared/models/media_models.dart';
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
    transitionsBuilder: (context, animation, secondaryAnimation, pageChild) {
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
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.videos,
                builder: (context, state) => const VideosScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.audio,
                builder: (context, state) => const MusicScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.photos,
                builder: (context, state) => const PhotosScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.browse,
                builder: (context, state) => const BrowseScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.search,
        pageBuilder: (context, state) => _fadeSlidePage<void>(
          state: state,
          child: const GlobalSearchScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.photoViewer,
        pageBuilder: (context, state) {
          final extra = state.extra;
          if (extra is PhotoEntry) {
            return _fadeSlidePage<void>(
              state: state,
              child: PhotoViewerScreen(photo: extra),
            );
          }
          return _fadeSlidePage<void>(
            state: state,
            child: const Scaffold(
              body: Center(child: Text('No photo selected.')),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.settings,
        pageBuilder: (context, state) => _fadeSlidePage<void>(
          state: state,
          child: const SettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsVideo,
        pageBuilder: (context, state) => _fadeSlidePage<void>(
          state: state,
          child: const VideoSettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsAudio,
        pageBuilder: (context, state) => _fadeSlidePage<void>(
          state: state,
          child: const AudioSettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsLibrary,
        pageBuilder: (context, state) => _fadeSlidePage<void>(
          state: state,
          child: const LibrarySettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsCloud,
        pageBuilder: (context, state) => _fadeSlidePage<void>(
          state: state,
          child: const CloudSettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsCasting,
        pageBuilder: (context, state) => _fadeSlidePage<void>(
          state: state,
          child: const CastingSettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsStorage,
        pageBuilder: (context, state) => _fadeSlidePage<void>(
          state: state,
          child: const StorageSettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsDiagnostics,
        pageBuilder: (context, state) => _fadeSlidePage<void>(
          state: state,
          child: const DeviceDiagnosticsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.settingsAbout,
        pageBuilder: (context, state) => _fadeSlidePage<void>(
          state: state,
          child: const AboutSettingsScreen(),
        ),
      ),
    ],
  );
});
