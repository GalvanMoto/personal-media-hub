import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/core/theme/app_colors.dart';
import 'package:personal_media_hub/core/theme/app_theme.dart';
import 'package:personal_media_hub/shared/widgets/app_empty_state.dart';

void main() {
  test('AMOLED, Dark, and Light themes apply expected surfaces and accent colors', () {
    final amoled = AppTheme.build(AppThemePreset.amoled);
    final dark = AppTheme.build(AppThemePreset.dark, accent: AppAccentColor.teal);
    final light = AppTheme.build(AppThemePreset.light, accent: AppAccentColor.rose);

    expect(amoled.scaffoldBackgroundColor, AppColors.amoledBackground);
    expect(amoled.scaffoldBackgroundColor, const Color(0xFF000000));
    expect(dark.scaffoldBackgroundColor, AppColors.darkBackground);
    expect(dark.colorScheme.primary, AppAccentColor.teal.darkColor);
    expect(light.scaffoldBackgroundColor, AppColors.lightBackground);
    expect(light.brightness, Brightness.light);
    expect(light.colorScheme.primary, AppAccentColor.rose.lightColor);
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
            description: 'Grant access to continue.',
            actionLabel: 'Retry',
            onAction: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Nothing Here'), findsOneWidget);
    expect(find.text('Grant access to continue.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(tapped, isTrue);
  });
}
