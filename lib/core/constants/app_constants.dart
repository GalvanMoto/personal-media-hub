/// Application-wide constants and Drift preference keys shared across modules.
abstract final class AppConstants {
  static const String appName = 'Personal Media Hub';
  static const String appVersion = '0.1.0';
  static const String databaseName = 'personal_media_hub';

  /// Non-negotiable default: YouTube uploads MUST default to private.
  static const String defaultYouTubePrivacy = 'private';

  /// Persisted preference keys stored inside Drift `app_settings`.
  static const String settingThemeMode = 'ui.theme_mode';
  static const String settingDefaultTab = 'ui.default_tab';
  static const String settingAnimationsEnabled = 'ui.animations_enabled';
  static const String settingLanguage = 'ui.language';
  static const String settingPreviewData = 'ui.preview_data';

  static const String settingVideoSpeed = 'video.default_speed';
  static const String settingVideoGestures = 'video.gestures_enabled';
  static const String settingVideoZoom = 'video.default_zoom';
  static const String settingVideoResume = 'video.resume_playback';
  static const String settingVideoSubtitles = 'video.subtitles_enabled';
  static const String settingVideoSubtitleSize = 'video.subtitle_size';
  static const String settingVideoDecoder = 'video.decoder_preference';

  static const String settingAudioCrossfade = 'audio.crossfade_seconds';
  static const String settingAudioBackground = 'audio.background_playback';
  static const String settingAudioSleepTimer = 'audio.sleep_timer_minutes';

  static const String settingLibraryAutoScan = 'library.auto_scan';
  static const String settingLibraryThumbQuality = 'library.thumbnail_quality';

  static const String settingCastAutoDiscover = 'casting.auto_discover';
  static const String settingCastDefaultProtocol = 'casting.default_protocol';

  static const String settingRecentSearches = 'search.recent_queries';

  /// Network timeouts.
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 30);
  static const Duration sendTimeout = Duration(seconds: 30);

  /// Default page size for paginated library queries.
  static const int defaultPageSize = 40;
  static const int maxRecentSearches = 10;
}
