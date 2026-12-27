import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/di/providers.dart';
import '../core/router/app_routes.dart';
import '../core/theme/app_spacing.dart';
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
                      child: navigationShell,
                    ),
                  ),
                ],
              ),
            )
          : Scaffold(
              extendBody: true,
              body: navigationShell,
              bottomNavigationBar: AppBottomNavigation(
                items: _primaryDestinations,
                selectedIndex: navigationShell.currentIndex,
                onSelected: (i) => _onDestinationSelected(ref, i),
                onSearch: () => unawaited(context.push(AppRoutes.search)),
                haptics: haptics,
              ),
            ),
    );
  }
}
