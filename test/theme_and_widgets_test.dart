import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/core/theme/app_colors.dart';
import 'package:personal_media_hub/core/theme/app_theme.dart';
import 'package:personal_media_hub/shared/widgets/app_empty_state.dart';

void main() {
  test('AMOLED theme uses pure black and Light theme uses bright daylight surface', () {
    final amoled = AppTheme.build(AppThemePreset.amoled);
    final dark = AppTheme.build(AppThemePreset.dark);
    final light = AppTheme.build(AppThemePreset.light);

    expect(amoled.scaffoldBackgroundColor, AppColors.amoledBackground);
    expect(amoled.scaffoldBackgroundColor, const Color(0xFF000000));
    expect(dark.scaffoldBackgroundColor, AppColors.darkBackground);
    expect(light.scaffoldBackgroundColor, AppColors.lightBackground);
    expect(light.brightness, Brightness.light);
  });

  testWidgets('AppEmptyState renders title, description, and optional action', (tester) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(AppThemePreset.amoled),
        home: Scaffold(
          body: AppEmptyState(
            icon: Icons.movie_outlined,
            title: 'Nothing Here',
            description: 'Module not started yet.',
            actionLabel: 'Retry',
            onAction: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Nothing Here'), findsOneWidget);
    expect(find.text('Module not started yet.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(tapped, isTrue);
  });
}
