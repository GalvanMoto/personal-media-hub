import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/di/providers.dart';
import '../core/router/app_router.dart';
import '../core/theme/app_theme.dart';

class PersonalMediaHubApp extends ConsumerWidget {
  const PersonalMediaHubApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themePreset = ref.watch(activeThemePresetProvider);
    final router = ref.watch(appRouterProvider);
    final overlayBrightness = themePreset.isDark ? Brightness.light : Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: overlayBrightness,
        systemNavigationBarIconBrightness: overlayBrightness,
      ),
      child: MaterialApp.router(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(themePreset),
        routerConfig: router,
      ),
    );
  }
}
