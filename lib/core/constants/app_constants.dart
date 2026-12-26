/// Application-wide constants shared across features and core infrastructure.
abstract final class AppConstants {
  static const String appName = 'Personal Media Hub';
  static const String appVersion = '0.1.0';
  static const String databaseName = 'personal_media_hub';

  /// Non-negotiable default: YouTube uploads MUST default to private.
  static const String defaultYouTubePrivacy = 'private';

  /// Theme preference key stored inside Drift AppSettings.
  static const String settingThemeMode = 'ui.theme_mode';

  /// Network timeouts (milliseconds / durations).
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 30);
  static const Duration sendTimeout = Duration(seconds: 30);

  /// Default page size for paginated library queries.
  static const int defaultPageSize = 40;
}
