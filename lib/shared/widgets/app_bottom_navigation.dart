import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import 'glass.dart';
import 'media_hub_logo.dart';

class AppNavItem {
  const AppNavItem({required this.label, required this.icon, required this.selectedIcon});

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Floating frosted pill. Content scrolls behind it; the marker springs between tabs.
class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  final List<AppNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final background = context.surfaces.background;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [background.withValues(alpha: 0), background.withValues(alpha: 0.85)],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            math.max(bottomInset, AppSpacing.sm) + AppSpacing.xxs,
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: GlassSurface(
                child: SizedBox(
                  height: AppSpacing.navBarHeight,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final slot = (constraints.maxWidth - 12) / items.length;
                      return Stack(
                        children: [
                          AnimatedPositioned(
                            duration: AppMotion.effective(context, AppMotion.slow),
                            curve: AppMotion.elastic,
                            left: 6 + slot * selectedIndex,
                            top: 6,
                            bottom: 6,
                            width: slot,
                            child: const _Marker(),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              children: [
                                for (var i = 0; i < items.length; i++)
                                  Expanded(
                                    child: _NavButton(
                                      item: items[i],
                                      selected: i == selectedIndex,
                                      onTap: () => onSelected(i),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The same navigation down the side, for landscape phones and tablets. With enough
/// room it becomes a sidebar with labels beside the icons.
class AppSideNavigation extends StatelessWidget {
  const AppSideNavigation({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.extended,
    super.key,
  });

  final List<AppNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool extended;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, 0, AppSpacing.sm),
      child: Column(
        mainAxisAlignment: extended ? MainAxisAlignment.start : MainAxisAlignment.center,
        children: [
          if (extended)
            SizedBox(
              width: 220,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, 0, AppSpacing.lg),
                child: Row(
                  children: [
                    const MediaHubLogo(size: 36),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        AppConstants.appName,
                        maxLines: 2,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Flexible(
            child: GlassSurface(
              borderRadius: AppSpacing.borderRadiusSheet,
              color: context.surfaces.surfaceElevated,
              child: SizedBox(
                width: extended ? 220 : 80,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final slot = math.min(
                      extended ? 54.0 : 62.0,
                      (constraints.maxHeight - 12) / items.length,
                    );
                    return SizedBox(
                      height: slot * items.length + 12,
                      child: Stack(
                        children: [
                          AnimatedPositioned(
                            duration: AppMotion.effective(context, AppMotion.slow),
                            curve: AppMotion.elastic,
                            left: 6,
                            right: 6,
                            top: 6 + slot * selectedIndex,
                            height: slot,
                            child: const _Marker(),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(6),
                            child: Column(
                              children: [
                                for (var i = 0; i < items.length; i++)
                                  SizedBox(
                                    height: slot,
                                    width: double.infinity,
                                    child: _NavButton(
                                      item: items[i],
                                      selected: i == selectedIndex,
                                      inline: extended,
                                      onTap: () => onSelected(i),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Marker extends StatelessWidget {
  const _Marker();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: context.surfaces.accent.withValues(alpha: 0.18),
          borderRadius: const BorderRadius.all(Radius.circular(26)),
        ),
      );
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
    this.inline = false,
  });

  final AppNavItem item;
  final bool selected;
  final bool inline;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final color = selected ? surfaces.accent : surfaces.textSecondary;
    final textTheme = Theme.of(context).textTheme;
    final icon = Icon(selected ? item.selectedIcon : item.icon, size: 23, color: color);
    final label = Text(
      item.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
      style: (inline ? textTheme.titleMedium! : textTheme.labelSmall!).copyWith(
        color: color,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: PressScale(
        scale: 0.9,
        child: InkWell(
          onTap: onTap,
          borderRadius: const BorderRadius.all(Radius.circular(26)),
          child: inline
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Row(
                    children: [icon, const SizedBox(width: 14), Expanded(child: label)],
                  ),
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [icon, const SizedBox(height: 3), label],
                ),
        ),
      ),
    );
  }
}
