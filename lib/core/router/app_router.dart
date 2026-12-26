import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_shell.dart';
import '../../features/home/presentation/home_foundation_screen.dart';
import '../../features/settings/presentation/foundation_settings_screen.dart';
import '../../shared/widgets/app_empty_state.dart';
import 'app_routes.dart';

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
                builder: (context, state) => const HomeFoundationScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.videos,
                builder: (context, state) => const AppEmptyState(
                  icon: Icons.movie_outlined,
                  title: 'Video Module Not Started',
                  description:
                      'Media3 playback, native SurfaceView HDR rendering, subtitles, '
                      'and local video indexing are planned for Phase 3.',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.audio,
                builder: (context, state) => const AppEmptyState(
                  icon: Icons.music_note_outlined,
                  title: 'Audio Module Not Started',
                  description:
                      'Background playback via MediaLibraryService, playlists, '
                      'lossless FLAC support, and queue controls are planned for Phase 3.',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.photos,
                builder: (context, state) => const AppEmptyState(
                  icon: Icons.photo_library_outlined,
                  title: 'Photos Module Not Started',
                  description:
                      'Gallery browsing, EXIF inspection, duplicate detection, '
                      'and lossless optimization are planned for Phase 4.',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.browse,
                builder: (context, state) => const AppEmptyState(
                  icon: Icons.folder_outlined,
                  title: 'Browse & Integrations Not Started',
                  description:
                      'SAF file manager (Phase 4), Google Drive & YouTube private-by-default '
                      'uploads (Phase 5), and Cast/DLNA/Sharesheet (Phase 6) are not built yet.',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => const FoundationSettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
