import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/di/providers.dart';
import '../core/router/app_routes.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_spacing.dart';
import '../features/player/presentation/mini_player.dart';
import '../shared/widgets/app_bottom_navigation.dart';

const List<AppNavItem> _primaryDestinations = [
  AppNavItem(label: 'Home', icon: Icons.home_outlined, selectedIcon: Icons.home_rounded),
  AppNavItem(label: 'Videos', icon: Icons.movie_outlined, selectedIcon: Icons.movie_rounded),
  AppNavItem(label: 'Music', icon: Icons.music_note_outlined, selectedIcon: Icons.music_note_rounded),
  AppNavItem(label: 'Photos', icon: Icons.photo_library_outlined, selectedIcon: Icons.photo_library_rounded),
  AppNavItem(label: 'Browse', icon: Icons.folder_outlined, selectedIcon: Icons.folder_rounded),
];

/// Holds the five tabs. Each keeps its place; Android back returns to Home first.
/// Navigation floats at the bottom on phones and moves to the side on wide screens.
class AppShell extends ConsumerWidget {
  const AppShell({
    required this.navigationShell,
    super.key,
  });

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(WidgetRef ref, int index) {
    if (ref.read(hapticsEnabledProvider)) {
      unawaited(HapticFeedback.selectionClick());
    }
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final useSide = width >= AppSpacing.railBreakpoint;
    final isOnHome = navigationShell.currentIndex == 0;
    final haptics = ref.watch(hapticsEnabledProvider);
    final hasMusic = ref.watch(hasMusicProvider);
    // Grows into place, so the page above moves out of its way smoothly.
    final miniPlayer = AnimatedSize(
      duration: AppMotion.effective(context, AppMotion.medium),
      curve: AppMotion.standard,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      child: hasMusic
          ? const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Center(
                heightFactor: 1,
                child: SizedBox(width: 480, child: MiniPlayer()),
              ),
            )
          : const SizedBox(width: double.infinity),
    );

    return PopScope<void>(
      canPop: isOnHome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !isOnHome) navigationShell.goBranch(0);
      },
      child: useSide
          ? Scaffold(
              body: Row(
                children: [
                  SafeArea(
                    right: false,
                    child: AppSideNavigation(
                      items: _primaryDestinations,
                      selectedIndex: navigationShell.currentIndex,
                      onSelected: (i) => _onDestinationSelected(ref, i),
                      extended: width >= AppSpacing.sidebarBreakpoint,
                      haptics: haptics,
                    ),
                  ),
                  Expanded(
                    child: MediaQuery.removePadding(
                      context: context,
                      removeLeft: true,
                      child: _MiniPlayerInset(
                        extra: hasMusic ? MiniPlayer.height + AppSpacing.sm : 0,
                        miniPlayer: miniPlayer,
                        child: navigationShell,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : Scaffold(
              extendBody: true,
              body: navigationShell,
              bottomNavigationBar: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  miniPlayer,
                  AppBottomNavigation(
                    items: _primaryDestinations,
                    selectedIndex: navigationShell.currentIndex,
                    onSelected: (i) => _onDestinationSelected(ref, i),
                    onSearch: () => unawaited(context.push(AppRoutes.search)),
                    haptics: haptics,
                  ),
                ],
              ),
            ),
    );
  }
}

/// Floats the mini player over the page when the navigation is at the side, and tells
/// the page how much room it takes.
class _MiniPlayerInset extends StatelessWidget {
  const _MiniPlayerInset({
    required this.extra,
    required this.miniPlayer,
    required this.child,
  });

  final double extra;
  final Widget miniPlayer;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottom = media.padding.bottom;
    return Stack(
      fit: StackFit.expand,
      children: [
        MediaQuery(
          data: media.copyWith(padding: media.padding.copyWith(bottom: bottom + extra)),
          child: child,
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: bottom > AppSpacing.sm ? bottom : AppSpacing.sm,
          child: miniPlayer,
        ),
      ],
    );
  }
}
