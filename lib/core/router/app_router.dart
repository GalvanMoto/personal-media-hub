import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_shell.dart';
import '../../app/tab_switcher.dart';
import '../../features/audio/presentation/music_screen.dart';
import '../../features/file_manager/presentation/browse_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/photos/presentation/photo_editor_screen.dart';
import '../../features/photos/presentation/photo_viewer_screen.dart';
import '../../features/photos/presentation/photos_screen.dart';
import '../../features/player/application/player_controller.dart';
import '../../features/player/presentation/now_playing_screen.dart';
import '../../features/player/presentation/video_player_screen.dart';
import '../../features/search/presentation/global_search_screen.dart';
import '../../features/settings/presentation/permissions_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/settings_subscreens.dart';
import '../../features/videos/presentation/videos_screen.dart';
import '../database/app_database.dart';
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

/// The music player rises from the mini player at the bottom.
CustomTransitionPage<void> _risingPage(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: AppMotion.slow,
      reverseTransitionDuration: AppMotion.medium,
      transitionsBuilder: (context, animation, _, pageChild) =>
          MediaQuery.disableAnimationsOf(context)
              ? pageChild
              : SlideTransition(
                  position: animation.drive(
                    Tween(begin: const Offset(0, 1), end: Offset.zero)
                        .chain(CurveTween(curve: AppMotion.page)),
                  ),
                  child: pageChild,
                ),
    );

/// Named outright, because the router only picks this page type by itself when it
/// recognises the kind of app it is in. The movement comes from the theme.
MaterialPage<void> _page(GoRouterState state, Widget child) =>
    MaterialPage<void>(key: state.pageKey, child: child);

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      StatefulShellRoute(
        navigatorContainerBuilder: (_, navigationShell, children) =>
            TabSwitcher(index: navigationShell.currentIndex, children: children),
        pageBuilder: (_, state, navigationShell) =>
            _page(state, AppShell(navigationShell: navigationShell)),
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
        pageBuilder: (_, state) => _page(state, const GlobalSearchScreen()),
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
        path: AppRoutes.photoEditor,
        pageBuilder: (_, state) {
          final extra = state.extra;
          return _fadePage(
            state: state,
            child: extra is MediaFileRow
                ? PhotoEditorScreen(file: extra)
                : const Scaffold(
                    body: Center(child: Text('This photo is no longer available.')),
                  ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.videoPlayer,
        pageBuilder: (_, state) {
          final extra = state.extra;
          return _fadePage(
            state: state,
            child: extra is PlayerItem
                ? VideoPlayerScreen(item: extra)
                : const Scaffold(
                    body: Center(child: Text('This video is no longer available.')),
                  ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.nowPlaying,
        pageBuilder: (_, state) => _risingPage(state, const NowPlayingScreen()),
      ),
      GoRoute(
        path: AppRoutes.settings,
        pageBuilder: (_, state) => _page(state, const SettingsScreen()),
      ),
      GoRoute(
        path: AppRoutes.settingsPermissions,
        pageBuilder: (_, state) => _page(state, const PermissionsScreen()),
      ),
      GoRoute(
        path: AppRoutes.settingsColorOs,
        pageBuilder: (_, state) => _page(state, const ColorOsGuidanceScreen()),
      ),
      GoRoute(
        path: AppRoutes.settingsLibrary,
        pageBuilder: (_, state) => _page(state, const LibrarySettingsScreen()),
      ),
      GoRoute(
        path: AppRoutes.settingsCloud,
        pageBuilder: (_, state) => _page(state, const CloudSettingsScreen()),
      ),
      GoRoute(
        path: AppRoutes.settingsStorage,
        pageBuilder: (_, state) => _page(state, const StorageSettingsScreen()),
      ),
      GoRoute(
        path: AppRoutes.settingsDuplicates,
        pageBuilder: (_, state) => _page(state, const DuplicatesScreen()),
      ),
      GoRoute(
        path: AppRoutes.settingsDiagnostics,
        pageBuilder: (_, state) => _page(state, const DeviceDiagnosticsScreen()),
      ),
      GoRoute(
        path: AppRoutes.settingsAbout,
        pageBuilder: (_, state) => _page(state, const AboutSettingsScreen()),
      ),
    ],
  );
});
