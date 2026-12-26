import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/app_preferences.dart';
import '../../shared/models/device_diagnostics.dart';
import '../../shared/models/media_models.dart';
import '../../shared/repositories/media_repositories.dart';
import '../../shared/repositories/settings_repository.dart';
import '../constants/app_constants.dart';
import '../database/app_database.dart';
import '../database/daos/foundation_dao.dart';
import '../logging/app_logger.dart';
import '../network/dio_client.dart';
import '../platform/device_diagnostics_service.dart';
import '../preview/preview_repositories.dart';
import '../theme/app_theme.dart';

/// Structured logger shared across core and features.
final appLoggerProvider = Provider<AppLogger>((ref) => AppLogger());

/// Base HTTP client (no auth tokens injected yet).
final dioClientProvider = Provider<Dio>((ref) {
  return createBaseDioClient(ref.watch(appLoggerProvider));
});

/// Local-first Drift SQLite database instance (closed cleanly on scope disposal).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final foundationDaoProvider = Provider<FoundationDao>((ref) {
  return ref.watch(appDatabaseProvider).foundationDao;
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return DriftSettingsRepository(ref.watch(foundationDaoProvider));
});

/// AsyncNotifier holding all persisted [AppPreferences] from Drift `app_settings`.
class AppPreferencesNotifier extends AsyncNotifier<AppPreferences> {
  @override
  Future<AppPreferences> build() {
    return ref.watch(settingsRepositoryProvider).loadPreferences();
  }

  Future<void> _save(
    String key,
    Object value,
    AppPreferences Function(AppPreferences current) transform,
  ) async {
    final current = state.asData?.value ?? const AppPreferences();
    state = AsyncData(transform(current));
    await ref.read(settingsRepositoryProvider).updateSetting(key, value);
  }

  Future<void> setThemePreset(AppThemePreset preset) => _save(
        AppConstants.settingThemeMode,
        preset.storageKey,
        (c) => c.copyWith(themePreset: preset),
      );

  Future<void> setDefaultTabIndex(int index) => _save(
        AppConstants.settingDefaultTab,
        index.clamp(0, 4),
        (c) => c.copyWith(defaultTabIndex: index.clamp(0, 4)),
      );

  Future<void> setAnimationsEnabled(bool enabled) => _save(
        AppConstants.settingAnimationsEnabled,
        enabled,
        (c) => c.copyWith(animationsEnabled: enabled),
      );

  Future<void> setLanguageCode(String code) => _save(
        AppConstants.settingLanguage,
        code,
        (c) => c.copyWith(languageCode: code),
      );

  Future<void> setPreviewDataEnabled(bool enabled) async {
    await _save(
      AppConstants.settingPreviewData,
      enabled,
      (c) => c.copyWith(previewDataEnabled: enabled),
    );
    if (!enabled) {
      ref.read(playbackSessionProvider.notifier).clear();
    }
  }

  Future<void> setDefaultVideoSpeed(double speed) => _save(
        AppConstants.settingVideoSpeed,
        speed,
        (c) => c.copyWith(defaultVideoSpeed: speed),
      );

  Future<void> setVideoGesturesEnabled(bool enabled) => _save(
        AppConstants.settingVideoGestures,
        enabled,
        (c) => c.copyWith(videoGesturesEnabled: enabled),
      );

  Future<void> setDefaultZoomMode(String mode) => _save(
        AppConstants.settingVideoZoom,
        mode,
        (c) => c.copyWith(defaultZoomMode: mode),
      );

  Future<void> setResumePlaybackEnabled(bool enabled) => _save(
        AppConstants.settingVideoResume,
        enabled,
        (c) => c.copyWith(resumePlaybackEnabled: enabled),
      );

  Future<void> setSubtitlesEnabled(bool enabled) => _save(
        AppConstants.settingVideoSubtitles,
        enabled,
        (c) => c.copyWith(subtitlesEnabled: enabled),
      );

  Future<void> setSubtitleSize(String size) => _save(
        AppConstants.settingVideoSubtitleSize,
        size,
        (c) => c.copyWith(subtitleSize: size),
      );

  Future<void> setDecoderPreference(String pref) => _save(
        AppConstants.settingVideoDecoder,
        pref,
        (c) => c.copyWith(decoderPreference: pref),
      );

  Future<void> setAudioCrossfadeSeconds(int seconds) => _save(
        AppConstants.settingAudioCrossfade,
        seconds,
        (c) => c.copyWith(audioCrossfadeSeconds: seconds),
      );

  Future<void> setBackgroundPlaybackEnabled(bool enabled) => _save(
        AppConstants.settingAudioBackground,
        enabled,
        (c) => c.copyWith(backgroundPlaybackEnabled: enabled),
      );

  Future<void> setSleepTimerMinutes(int minutes) => _save(
        AppConstants.settingAudioSleepTimer,
        minutes,
        (c) => c.copyWith(sleepTimerMinutes: minutes),
      );

  Future<void> setAutoScanEnabled(bool enabled) => _save(
        AppConstants.settingLibraryAutoScan,
        enabled,
        (c) => c.copyWith(autoScanEnabled: enabled),
      );

  Future<void> setThumbnailQuality(String quality) => _save(
        AppConstants.settingLibraryThumbQuality,
        quality,
        (c) => c.copyWith(thumbnailQuality: quality),
      );

  Future<void> setCastAutoDiscoverEnabled(bool enabled) => _save(
        AppConstants.settingCastAutoDiscover,
        enabled,
        (c) => c.copyWith(castAutoDiscoverEnabled: enabled),
      );

  Future<void> setDefaultCastProtocol(String protocol) => _save(
        AppConstants.settingCastDefaultProtocol,
        protocol,
        (c) => c.copyWith(defaultCastProtocol: protocol),
      );

  Future<void> addRecentSearch(String query) async {
    final normalized = query.trim();
    if (normalized.isEmpty) return;
    final current = state.asData?.value ?? const AppPreferences();
    final updated = <String>[
      normalized,
      ...current.recentSearches.where((s) => s.toLowerCase() != normalized.toLowerCase()),
    ].take(AppConstants.maxRecentSearches).toList(growable: false);
    state = AsyncData(current.copyWith(recentSearches: updated));
    await ref.read(settingsRepositoryProvider).addRecentSearch(normalized);
  }

  Future<void> clearRecentSearches() async {
    final current = state.asData?.value ?? const AppPreferences();
    state = AsyncData(current.copyWith(recentSearches: const <String>[]));
    await ref.read(settingsRepositoryProvider).clearRecentSearches();
  }
}

final appPreferencesProvider =
    AsyncNotifierProvider<AppPreferencesNotifier, AppPreferences>(AppPreferencesNotifier.new);

/// Convenience theme preset provider derived from [appPreferencesProvider].
final activeThemePresetProvider = Provider<AppThemePreset>((ref) {
  return ref.watch(appPreferencesProvider).asData?.value.themePreset ?? AppThemePreset.amoled;
});

/// Convenience animations flag derived from [appPreferencesProvider].
final animationsEnabledProvider = Provider<bool>((ref) {
  return ref.watch(appPreferencesProvider).asData?.value.animationsEnabled ?? true;
});

/// Strictly separated flag toggling UI preview data (default FALSE in production).
final previewDataEnabledProvider = Provider<bool>((ref) {
  return ref.watch(appPreferencesProvider).asData?.value.previewDataEnabled ?? false;
});

/// Kept for Phase 1 DB integrity check compatibility.
final dbSchemaVersionProvider = FutureProvider<int>((ref) {
  return ref.watch(settingsRepositoryProvider).getDatabaseSchemaVersion();
});

/// Native Kotlin diagnostics bridge (Pigeon).
final deviceDiagnosticsServiceProvider = Provider<DeviceDiagnosticsService>((ref) {
  return PigeonDeviceDiagnosticsService();
});

/// Live hardware/ColorOS/HDR/codec/storage/permission snapshot from Android APIs.
final deviceDiagnosticsProvider = FutureProvider<DeviceDiagnostics>((ref) {
  return ref.watch(deviceDiagnosticsServiceProvider).fetchDiagnostics();
});

// ---------------------------------------------------------------------------
// Media repository DI (swaps strictly between Empty production vs Preview layer)
// ---------------------------------------------------------------------------

final mediaRepositoryProvider = Provider<MediaRepository>((ref) {
  return ref.watch(previewDataEnabledProvider)
      ? const PreviewMediaRepository()
      : const EmptyMediaRepository();
});

final videoRepositoryProvider = Provider<VideoRepository>((ref) {
  return ref.watch(previewDataEnabledProvider)
      ? const PreviewVideoRepository()
      : const EmptyVideoRepository();
});

final audioRepositoryProvider = Provider<AudioRepository>((ref) {
  return ref.watch(previewDataEnabledProvider)
      ? const PreviewAudioRepository()
      : const EmptyAudioRepository();
});

final photoRepositoryProvider = Provider<PhotoRepository>((ref) {
  return ref.watch(previewDataEnabledProvider)
      ? const PreviewPhotoRepository()
      : const EmptyPhotoRepository();
});

final playlistRepositoryProvider = Provider<PlaylistRepository>((ref) {
  return ref.watch(previewDataEnabledProvider)
      ? const PreviewPlaylistRepository()
      : const EmptyPlaylistRepository();
});

final playbackRepositoryProvider = Provider<PlaybackRepository>((ref) {
  return const EmptyPlaybackRepository();
});

/// Never swaps to fake connected services, even in UI preview mode.
final cloudAccountRepositoryProvider = Provider<CloudAccountRepository>((ref) {
  return const DisconnectedCloudAccountRepository();
});

// ---------------------------------------------------------------------------
// Shared playback session state (UI-only in Phase 2 — real Media3 engine in P3)
// ---------------------------------------------------------------------------

class PlaybackSessionNotifier extends Notifier<PlaybackSessionState> {
  @override
  PlaybackSessionState build() => PlaybackSessionState.idle;

  void selectTrack(AudioEntry track, {List<AudioEntry> queue = const <AudioEntry>[]}) {
    state = PlaybackSessionState(
      currentTrack: track,
      queue: queue.isEmpty ? <AudioEntry>[track] : queue,
      isPlaying: true,
      progress: 0.24,
      isPreviewSession: track.isPreview,
    );
  }

  void togglePlayPause() {
    if (!state.hasTrack) return;
    state = state.copyWith(isPlaying: !state.isPlaying);
  }

  void removeFromQueue(String trackId) {
    final updatedQueue = state.queue.where((t) => t.id != trackId).toList(growable: false);
    if (updatedQueue.isEmpty) {
      state = PlaybackSessionState.idle;
      return;
    }
    final nextTrack = state.currentTrack?.id == trackId
        ? updatedQueue.first
        : state.currentTrack;
    state = state.copyWith(currentTrack: nextTrack, queue: updatedQueue);
  }

  void clear() {
    state = PlaybackSessionState.idle;
  }
}

final playbackSessionProvider =
    NotifierProvider<PlaybackSessionNotifier, PlaybackSessionState>(
  PlaybackSessionNotifier.new,
);

// ---------------------------------------------------------------------------
// Data read providers consumed by screens
// ---------------------------------------------------------------------------

final libraryCountsProvider = FutureProvider<LibraryCounts>((ref) {
  return ref.watch(mediaRepositoryProvider).getCounts();
});

final recentMediaProvider = FutureProvider<List<RecentMediaItem>>((ref) {
  return ref.watch(mediaRepositoryProvider).getRecentlyPlayed();
});

final allFoldersProvider = FutureProvider<List<FolderEntry>>((ref) {
  return ref.watch(mediaRepositoryProvider).getFolders();
});

final videosListProvider = FutureProvider<List<VideoEntry>>((ref) {
  return ref.watch(videoRepositoryProvider).getVideos();
});

final continueWatchingProvider = FutureProvider<List<VideoEntry>>((ref) {
  return ref.watch(videoRepositoryProvider).getContinueWatching();
});

final audioTracksProvider = FutureProvider<List<AudioEntry>>((ref) {
  return ref.watch(audioRepositoryProvider).getTracks();
});

final audioAlbumsProvider = FutureProvider<List<AlbumEntry>>((ref) {
  return ref.watch(audioRepositoryProvider).getAlbums();
});

final audioArtistsProvider = FutureProvider<List<ArtistEntry>>((ref) {
  return ref.watch(audioRepositoryProvider).getArtists();
});

final audioGenresProvider = FutureProvider<List<String>>((ref) {
  return ref.watch(audioRepositoryProvider).getGenres();
});

final photosListProvider = FutureProvider<List<PhotoEntry>>((ref) {
  return ref.watch(photoRepositoryProvider).getPhotos();
});

final photoAlbumsProvider = FutureProvider<List<FolderEntry>>((ref) {
  return ref.watch(photoRepositoryProvider).getAlbums();
});

final playlistsProvider = FutureProvider<List<PlaylistSummary>>((ref) {
  return ref.watch(playlistRepositoryProvider).getPlaylists();
});

final connectedServicesProvider = FutureProvider<List<ConnectedServiceStatus>>((ref) {
  return ref.watch(cloudAccountRepositoryProvider).getServiceStatuses();
});
