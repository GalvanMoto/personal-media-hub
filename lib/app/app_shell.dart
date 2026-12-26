import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/di/providers.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_theme.dart';
import '../features/audio/presentation/queue_sheet.dart';
import '../shared/widgets/app_bottom_navigation.dart';
import '../shared/widgets/mini_player.dart';

const List<AppNavItem> _primaryDestinations = [
  AppNavItem(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
  ),
  AppNavItem(
    label: 'Videos',
    icon: Icons.movie_outlined,
    selectedIcon: Icons.movie_rounded,
  ),
  AppNavItem(
    label: 'Music',
    icon: Icons.music_note_outlined,
    selectedIcon: Icons.music_note_rounded,
  ),
  AppNavItem(
    label: 'Photos',
    icon: Icons.photo_library_outlined,
    selectedIcon: Icons.photo_library_rounded,
  ),
  AppNavItem(
    label: 'Browse',
    icon: Icons.folder_outlined,
    selectedIcon: Icons.folder_rounded,
  ),
];

/// Responsive 5-destination shell preserving tab state, scroll positions,
/// Android back navigation (non-Home tabs return to Home first), and the shared MiniPlayer.
class AppShell extends ConsumerWidget {
  const AppShell({
    required this.navigationShell,
    super.key,
  });

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  void _openQueue(BuildContext context) {
    QueueBottomSheet.show(context);
  }

  void _showMiniPlayerInfo(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Mini-player UI preview only. Real Media3 audio playback arrives in Phase 3.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= AppSpacing.expandedWidthBreakpoint;
    final surfaces = context.surfaces;
    final animationsEnabled = ref.watch(animationsEnabledProvider);
    final session = ref.watch(playbackSessionProvider);

    final miniPlayer = MiniPlayer(
      session: session,
      animationsEnabled: animationsEnabled,
      onTogglePlayPause: () => ref.read(playbackSessionProvider.notifier).togglePlayPause(),
      onOpenQueue: () => _openQueue(context),
      onTap: () => _showMiniPlayerInfo(context),
      onClose: () => ref.read(playbackSessionProvider.notifier).clear(),
    );

    final isOnHome = navigationShell.currentIndex == 0;

    return PopScope<void>(
      canPop: isOnHome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !isOnHome) {
          navigationShell.goBranch(0);
        }
      },
      child: useRail
          ? Scaffold(
              body: Row(
                children: [
                  NavigationRail(
                    selectedIndex: navigationShell.currentIndex,
                    onDestinationSelected: _onDestinationSelected,
                    labelType: NavigationRailLabelType.all,
                    destinations: _primaryDestinations
                        .map(
                          (d) => NavigationRailDestination(
                            icon: Icon(d.icon),
                            selectedIcon: Icon(d.selectedIcon),
                            label: Text(d.label),
                          ),
                        )
                        .toList(growable: false),
                  ),
                  VerticalDivider(width: 1, color: surfaces.borderSubtle),
                  Expanded(
                    child: SafeArea(
                      left: false,
                      child: Column(
                        children: [
                          Expanded(child: navigationShell),
                          miniPlayer,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            )
          : Scaffold(
              body: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Expanded(child: navigationShell),
                    miniPlayer,
                  ],
                ),
              ),
              bottomNavigationBar: AppBottomNavigation(
                items: _primaryDestinations,
                selectedIndex: navigationShell.currentIndex,
                onSelected: _onDestinationSelected,
                animationsEnabled: animationsEnabled,
              ),
            ),
    );
  }
}
