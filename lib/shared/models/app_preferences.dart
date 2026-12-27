import 'package:flutter/foundation.dart';

import '../../core/theme/app_theme.dart';

/// Persisted real preferences stored in Drift `app_settings`.
/// ONLY settings that genuinely affect live behavior exist here.
@immutable
class AppPreferences {
  const AppPreferences({
    this.themePreset = AppThemePreset.system,
    this.accentColor = AppAccentColor.phone,
    this.defaultTabIndex = 0,
    this.photoGridLevel = 2,
    this.videoGridLevel = 0,
    this.animationsEnabled = true,
    this.hapticsEnabled = true,
    this.languageCode = 'system',
    this.autoScanEnabled = true,
    this.thumbnailQuality = 'balanced',
    this.scanNotificationsEnabled = true,
    this.lastScanAtMs,
    this.lastVideoGen,
    this.lastAudioGen,
    this.lastImageGen,
    this.recentSearches = const <String>[],
  });

  final AppThemePreset themePreset;
  final AppAccentColor accentColor;
  final int defaultTabIndex;

  /// Tile size in the galleries, from 0 (large) to 4 (small).
  final int photoGridLevel;
  final int videoGridLevel;
  final bool animationsEnabled;
  final bool hapticsEnabled;
  final String languageCode;
  final bool autoScanEnabled;
  final String thumbnailQuality;
  final bool scanNotificationsEnabled;
  final int? lastScanAtMs;
  final int? lastVideoGen;
  final int? lastAudioGen;
  final int? lastImageGen;
  final List<String> recentSearches;

  AppPreferences copyWith({
    AppThemePreset? themePreset,
    AppAccentColor? accentColor,
    int? defaultTabIndex,
    int? photoGridLevel,
    int? videoGridLevel,
    bool? animationsEnabled,
    bool? hapticsEnabled,
    String? languageCode,
    bool? autoScanEnabled,
    String? thumbnailQuality,
    bool? scanNotificationsEnabled,
    int? lastScanAtMs,
    int? lastVideoGen,
    int? lastAudioGen,
    int? lastImageGen,
    List<String>? recentSearches,
  }) {
    return AppPreferences(
      themePreset: themePreset ?? this.themePreset,
      accentColor: accentColor ?? this.accentColor,
      defaultTabIndex: defaultTabIndex ?? this.defaultTabIndex,
      photoGridLevel: photoGridLevel ?? this.photoGridLevel,
      videoGridLevel: videoGridLevel ?? this.videoGridLevel,
      animationsEnabled: animationsEnabled ?? this.animationsEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      languageCode: languageCode ?? this.languageCode,
      autoScanEnabled: autoScanEnabled ?? this.autoScanEnabled,
      thumbnailQuality: thumbnailQuality ?? this.thumbnailQuality,
      scanNotificationsEnabled: scanNotificationsEnabled ?? this.scanNotificationsEnabled,
      lastScanAtMs: lastScanAtMs ?? this.lastScanAtMs,
      lastVideoGen: lastVideoGen ?? this.lastVideoGen,
      lastAudioGen: lastAudioGen ?? this.lastAudioGen,
      lastImageGen: lastImageGen ?? this.lastImageGen,
      recentSearches: recentSearches ?? this.recentSearches,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppPreferences &&
        other.themePreset == themePreset &&
        other.accentColor == accentColor &&
        other.defaultTabIndex == defaultTabIndex &&
        other.photoGridLevel == photoGridLevel &&
        other.videoGridLevel == videoGridLevel &&
        other.animationsEnabled == animationsEnabled &&
        other.hapticsEnabled == hapticsEnabled &&
        other.languageCode == languageCode &&
        other.autoScanEnabled == autoScanEnabled &&
        other.thumbnailQuality == thumbnailQuality &&
        other.scanNotificationsEnabled == scanNotificationsEnabled &&
        other.lastScanAtMs == lastScanAtMs &&
        other.lastVideoGen == lastVideoGen &&
        other.lastAudioGen == lastAudioGen &&
        other.lastImageGen == lastImageGen &&
        listEquals(other.recentSearches, recentSearches);
  }

  @override
  int get hashCode => Object.hash(
        themePreset,
        accentColor,
        defaultTabIndex,
        photoGridLevel,
        videoGridLevel,
        animationsEnabled,
        hapticsEnabled,
        languageCode,
        autoScanEnabled,
        thumbnailQuality,
        scanNotificationsEnabled,
        lastScanAtMs,
        lastVideoGen,
        lastAudioGen,
        lastImageGen,
        Object.hashAll(recentSearches),
      );
}
