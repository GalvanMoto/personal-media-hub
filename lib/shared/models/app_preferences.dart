import 'package:flutter/foundation.dart';

import '../../core/theme/app_theme.dart';

/// Typed user preferences persisted locally inside Drift `app_settings`.
///
/// Only genuine preferences live here — never OAuth tokens or fictional cloud state.
@immutable
class AppPreferences {
  const AppPreferences({
    this.themePreset = AppThemePreset.amoled,
    this.defaultTabIndex = 0,
    this.animationsEnabled = true,
    this.languageCode = 'system',
    this.previewDataEnabled = false,
    this.defaultVideoSpeed = 1.0,
    this.videoGesturesEnabled = true,
    this.defaultZoomMode = 'fit',
    this.resumePlaybackEnabled = true,
    this.subtitlesEnabled = true,
    this.subtitleSize = 'medium',
    this.decoderPreference = 'auto',
    this.audioCrossfadeSeconds = 0,
    this.backgroundPlaybackEnabled = true,
    this.sleepTimerMinutes = 0,
    this.autoScanEnabled = true,
    this.thumbnailQuality = 'balanced',
    this.castAutoDiscoverEnabled = false,
    this.defaultCastProtocol = 'auto',
    this.recentSearches = const <String>[],
  });

  final AppThemePreset themePreset;
  final int defaultTabIndex;
  final bool animationsEnabled;
  final String languageCode;
  final bool previewDataEnabled;

  final double defaultVideoSpeed;
  final bool videoGesturesEnabled;
  final String defaultZoomMode;
  final bool resumePlaybackEnabled;
  final bool subtitlesEnabled;
  final String subtitleSize;
  final String decoderPreference;

  final int audioCrossfadeSeconds;
  final bool backgroundPlaybackEnabled;
  final int sleepTimerMinutes;

  final bool autoScanEnabled;
  final String thumbnailQuality;

  final bool castAutoDiscoverEnabled;
  final String defaultCastProtocol;

  final List<String> recentSearches;

  AppPreferences copyWith({
    AppThemePreset? themePreset,
    int? defaultTabIndex,
    bool? animationsEnabled,
    String? languageCode,
    bool? previewDataEnabled,
    double? defaultVideoSpeed,
    bool? videoGesturesEnabled,
    String? defaultZoomMode,
    bool? resumePlaybackEnabled,
    bool? subtitlesEnabled,
    String? subtitleSize,
    String? decoderPreference,
    int? audioCrossfadeSeconds,
    bool? backgroundPlaybackEnabled,
    int? sleepTimerMinutes,
    bool? autoScanEnabled,
    String? thumbnailQuality,
    bool? castAutoDiscoverEnabled,
    String? defaultCastProtocol,
    List<String>? recentSearches,
  }) {
    return AppPreferences(
      themePreset: themePreset ?? this.themePreset,
      defaultTabIndex: defaultTabIndex ?? this.defaultTabIndex,
      animationsEnabled: animationsEnabled ?? this.animationsEnabled,
      languageCode: languageCode ?? this.languageCode,
      previewDataEnabled: previewDataEnabled ?? this.previewDataEnabled,
      defaultVideoSpeed: defaultVideoSpeed ?? this.defaultVideoSpeed,
      videoGesturesEnabled: videoGesturesEnabled ?? this.videoGesturesEnabled,
      defaultZoomMode: defaultZoomMode ?? this.defaultZoomMode,
      resumePlaybackEnabled: resumePlaybackEnabled ?? this.resumePlaybackEnabled,
      subtitlesEnabled: subtitlesEnabled ?? this.subtitlesEnabled,
      subtitleSize: subtitleSize ?? this.subtitleSize,
      decoderPreference: decoderPreference ?? this.decoderPreference,
      audioCrossfadeSeconds: audioCrossfadeSeconds ?? this.audioCrossfadeSeconds,
      backgroundPlaybackEnabled: backgroundPlaybackEnabled ?? this.backgroundPlaybackEnabled,
      sleepTimerMinutes: sleepTimerMinutes ?? this.sleepTimerMinutes,
      autoScanEnabled: autoScanEnabled ?? this.autoScanEnabled,
      thumbnailQuality: thumbnailQuality ?? this.thumbnailQuality,
      castAutoDiscoverEnabled: castAutoDiscoverEnabled ?? this.castAutoDiscoverEnabled,
      defaultCastProtocol: defaultCastProtocol ?? this.defaultCastProtocol,
      recentSearches: recentSearches ?? this.recentSearches,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppPreferences &&
        other.themePreset == themePreset &&
        other.defaultTabIndex == defaultTabIndex &&
        other.animationsEnabled == animationsEnabled &&
        other.languageCode == languageCode &&
        other.previewDataEnabled == previewDataEnabled &&
        other.defaultVideoSpeed == defaultVideoSpeed &&
        other.videoGesturesEnabled == videoGesturesEnabled &&
        other.defaultZoomMode == defaultZoomMode &&
        other.resumePlaybackEnabled == resumePlaybackEnabled &&
        other.subtitlesEnabled == subtitlesEnabled &&
        other.subtitleSize == subtitleSize &&
        other.decoderPreference == decoderPreference &&
        other.audioCrossfadeSeconds == audioCrossfadeSeconds &&
        other.backgroundPlaybackEnabled == backgroundPlaybackEnabled &&
        other.sleepTimerMinutes == sleepTimerMinutes &&
        other.autoScanEnabled == autoScanEnabled &&
        other.thumbnailQuality == thumbnailQuality &&
        other.castAutoDiscoverEnabled == castAutoDiscoverEnabled &&
        other.defaultCastProtocol == defaultCastProtocol &&
        listEquals(other.recentSearches, recentSearches);
  }

  @override
  int get hashCode => Object.hash(
        themePreset,
        defaultTabIndex,
        animationsEnabled,
        languageCode,
        previewDataEnabled,
        defaultVideoSpeed,
        videoGesturesEnabled,
        defaultZoomMode,
        resumePlaybackEnabled,
        subtitlesEnabled,
        subtitleSize,
        decoderPreference,
        audioCrossfadeSeconds,
        backgroundPlaybackEnabled,
        sleepTimerMinutes,
        autoScanEnabled,
        thumbnailQuality,
        castAutoDiscoverEnabled,
        defaultCastProtocol,
        Object.hashAll(recentSearches),
      );
}
