import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/di/providers.dart';
import '../core/router/app_router.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_theme.dart';

class PersonalMediaHubApp extends ConsumerWidget {
  const PersonalMediaHubApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = AppTheme.build(
      ref.watch(activeThemePresetProvider),
      accent: ref.watch(activeAccentColorProvider),
      systemPalette: ref.watch(systemPaletteProvider).asData?.value,
      platformBrightness: MediaQuery.platformBrightnessOf(context),
    );
    final animationsEnabled = ref.watch(animationsEnabledProvider);
    final router = ref.watch(appRouterProvider);
    final iconBrightness =
        theme.brightness == Brightness.dark ? Brightness.light : Brightness.dark;

    // Keeps the library in step with the phone's media from launch.
    ref.watch(mediaSyncProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
        statusBarIconBrightness: iconBrightness,
        systemNavigationBarIconBrightness: iconBrightness,
      ),
      child: _AppLifecycleBridge(
        child: MaterialApp.router(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: theme,
          routerConfig: router,
          scrollBehavior: const AppScrollBehavior(),
          // One place for the in-app Animations switch and Android's own setting.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: MediaQuery.disableAnimationsOf(context) || !animationsEnabled,
            ),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

class _AppLifecycleBridge extends ConsumerStatefulWidget {
  const _AppLifecycleBridge({required this.child});

  final Widget child;

  @override
  ConsumerState<_AppLifecycleBridge> createState() => _AppLifecycleBridgeState();
}

class _AppLifecycleBridgeState extends ConsumerState<_AppLifecycleBridge>
    with WidgetsBindingObserver {
  bool _initialTabApplied = false;
  bool _initialAutoScanChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(permissionsProvider.notifier).refresh());
      // The wallpaper may have changed while the app was in the background.
      ref.invalidate(systemPaletteProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Apply persisted Default Landing Tab once preferences finish loading.
    ref.listen(appPreferencesProvider, (_, next) {
      final prefs = next.asData?.value;
      if (prefs == null) return;
      if (!_initialTabApplied) {
        _initialTabApplied = true;
        if (prefs.defaultTabIndex != 0) {
          const tabRoutes = ['/home', '/videos', '/audio', '/photos', '/browse'];
          final target = tabRoutes[prefs.defaultTabIndex.clamp(0, 4)];
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) ref.read(appRouterProvider).go(target);
          });
        }
      }
      if (!_initialAutoScanChecked && prefs.autoScanEnabled) {
        _initialAutoScanChecked = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_maybeAutoScan());
        });
      }
    });
    return widget.child;
  }

  Future<void> _maybeAutoScan() async {
    try {
      final perms = await ref.read(permissionsProvider.future);
      final hasAnyMedia = perms.any(
        (p) =>
            p.category == 'Media' &&
            p.key != 'media_location' &&
            (p.status.name == 'granted' || p.status.name == 'limitedAccess'),
      );
      if (hasAnyMedia && mounted) {
        await ref.read(mediaSyncProvider.notifier).startIncrementalScan();
      }
    } catch (_) {
      // Permission channel may be unavailable during isolated tests or teardown.
    }
  }
}
