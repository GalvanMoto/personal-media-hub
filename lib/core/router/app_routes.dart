/// Canonical route paths used by GoRouter.
abstract final class AppRoutes {
  // Five primary shell destinations
  static const String home = '/home';
  static const String videos = '/videos';
  static const String audio = '/audio';
  static const String photos = '/photos';
  static const String browse = '/browse';

  // Full-screen / pushed routes outside bottom navigation
  static const String search = '/search';
  static const String photoViewer = '/photos/viewer';
  static const String settings = '/settings';
  static const String settingsVideo = '/settings/video';
  static const String settingsAudio = '/settings/audio';
  static const String settingsLibrary = '/settings/library';
  static const String settingsCloud = '/settings/cloud';
  static const String settingsCasting = '/settings/casting';
  static const String settingsStorage = '/settings/storage';
  static const String settingsDiagnostics = '/settings/diagnostics';
  static const String settingsAbout = '/settings/about';
}
