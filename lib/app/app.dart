import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/di/providers.dart';
import '../core/router/app_router.dart';
import '../core/theme/app_theme.dart';

class PersonalMediaHubApp extends ConsumerWidget {
  const PersonalMediaHubApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themePreset = ref.watch(themePresetProvider).maybeWhen(
          data: (preset) => preset,
          orElse: () => AppThemePreset.dark,
        );
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(themePreset),
      routerConfig: router,
    );
  }
}
