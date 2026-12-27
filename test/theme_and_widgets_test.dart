import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/core/theme/app_colors.dart';
import 'package:personal_media_hub/core/theme/app_motion.dart';
import 'package:personal_media_hub/core/theme/app_theme.dart';
import 'package:personal_media_hub/shared/widgets/app_empty_state.dart';
import 'package:personal_media_hub/shared/widgets/app_group.dart';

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

  test('Match phone follows the phone brightness and wallpaper accent', () {
    const palette = SystemPalette(
      darkAccent: Color(0xFFFFB3AD),
      onDarkAccent: Color(0xFF68000D),
      darkContainer: Color(0xFF350E17),
      lightAccent: Color(0xFFB32829),
      lightContainer: Color(0xFFFFDAD6),
    );
    ThemeData build(Brightness brightness, {AppAccentColor accent = AppAccentColor.phone}) =>
        AppTheme.build(
          AppThemePreset.system,
          accent: accent,
          systemPalette: palette,
          platformBrightness: brightness,
        );

    final night = build(Brightness.dark);
    expect(night.scaffoldBackgroundColor, AppColors.amoledBackground);
    expect(night.colorScheme.primary, palette.darkAccent);
    final day = build(Brightness.light);
    expect(day.scaffoldBackgroundColor, AppColors.lightBackground);
    expect(day.colorScheme.primary, palette.lightAccent);
    // A chosen accent wins over the wallpaper.
    final teal = build(Brightness.dark, accent: AppAccentColor.teal);
    expect(teal.colorScheme.primary, AppAccentColor.teal.darkColor);
  });

  testWidgets('a row keeps its value and arrow at the right edge', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(AppThemePreset.amoled),
        home: Scaffold(
          body: AppRow(title: 'Start on', value: 'Home', showChevron: true, onTap: () {}),
        ),
      ),
    );
    final row = tester.getRect(find.byType(AppRow));
    final arrow = tester.getRect(find.byIcon(Icons.chevron_right_rounded));
    expect(row.right - arrow.right, 16);
    expect(arrow.left - tester.getRect(find.text('Home')).right, lessThan(8));
  });

  test('a followed marker keeps moving while its target changes every frame', () {
    final follow = FollowSimulation(position: 0, velocity: 0, target: 0);
    for (var frame = 1; frame <= 12; frame++) {
      follow.target = frame / 4;
      follow.x(frame / 60);
    }
    expect(follow.x(12 / 60), greaterThan(2));
    expect(follow.x(1), closeTo(3, 0.01));
    expect(follow.dx(1), closeTo(0, 0.01));
  });

  test('the Android activity passes on the whole back gesture', () {
    final source = File('android/app/src/main/kotlin/dev/personal/mediahub/MainActivity.kt')
        .readAsStringSync();
    expect(source, contains('class MainActivity : FlutterActivity()'));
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
