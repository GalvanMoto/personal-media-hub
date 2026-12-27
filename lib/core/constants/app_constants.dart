/// Application-wide constants and Drift preference keys shared across modules.
abstract final class AppConstants {
  static const String appName = 'Personal Media Hub';
  static const String appVersion = '0.1.0';
  static const String databaseName = 'personal_media_hub';

  /// Non-negotiable default: YouTube uploads MUST default to private.
  static const String defaultYouTubePrivacy = 'private';

  /// Persisted real user settings stored in Drift `app_settings`.
  static const String settingThemeMode = 'ui.theme_mode';
  static const String settingAccentColor = 'ui.accent_color';
  static const String settingDefaultTab = 'ui.default_tab';
  static const String settingPhotoGridLevel = 'ui.photo_grid_level';
  static const String settingVideoGridLevel = 'ui.video_grid_level';
  static const String settingAnimationsEnabled = 'ui.animations_enabled';
  static const String settingHapticsEnabled = 'ui.haptics_enabled';
  static const String settingLanguage = 'ui.language';

  static const String settingLibraryAutoScan = 'library.auto_scan';
  static const String settingLibraryThumbQuality = 'library.thumbnail_quality';
  static const String settingScanNotifications = 'notifications.scan_progress';

  static const String settingLastScanAtMs = 'sync.last_scan_at_ms';
  static const String settingLastVideoGen = 'sync.last_video_gen';
  static const String settingIndexVersion = 'sync.index_version';

  /// Raise it when files are read differently, so that the next scan reads all of them.
  /// 2: the size of a picture is the one it is shown at, not the one it is stored at.
  static const int indexVersion = 2;
  static const String settingLastAudioGen = 'sync.last_audio_gen';
  static const String settingLastImageGen = 'sync.last_image_gen';

  static const String settingRecentSearches = 'search.recent_queries';

  /// Network timeouts.
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 30);
  static const Duration sendTimeout = Duration(seconds: 30);

  /// Default page size for paginated library queries.
  static const int defaultPageSize = 60;
  static const int maxRecentSearches = 10;
}
