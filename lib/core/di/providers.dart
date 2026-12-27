import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/app_preferences.dart';
import '../../shared/models/device_diagnostics.dart';
import '../../shared/repositories/settings_repository.dart';
import '../constants/app_constants.dart';
import '../database/app_database.dart';
import '../database/converters.dart';
import '../database/daos/foundation_dao.dart';
import '../database/daos/media_library_dao.dart';
import '../logging/app_logger.dart';
import '../network/dio_client.dart';
import '../platform/device_diagnostics_service.dart';
import '../platform/generated/system_api.g.dart';
import '../platform/system_platform_service.dart';
import '../theme/app_theme.dart';

/// Structured logger shared across core and features.
final appLoggerProvider = Provider<AppLogger>((ref) => AppLogger());

/// Base HTTP client.
final dioClientProvider = Provider<Dio>((ref) {
  return createBaseDioClient(ref.watch(appLoggerProvider));
});

/// Local-first Drift SQLite database (schemaVersion = 2).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final foundationDaoProvider = Provider<FoundationDao>((ref) {
  return ref.watch(appDatabaseProvider).foundationDao;
});

final mediaLibraryDaoProvider = Provider<MediaLibraryDao>((ref) {
  return ref.watch(appDatabaseProvider).mediaLibraryDao;
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return DriftSettingsRepository(ref.watch(foundationDaoProvider));
});

/// Native Kotlin diagnostics bridge (Pigeon).
final deviceDiagnosticsServiceProvider = Provider<DeviceDiagnosticsService>((ref) {
  return PigeonDeviceDiagnosticsService();
});

/// Native Kotlin permissions, MediaStore, ContentObserver, thumbnails, EXIF, SAF bridge.
final systemPlatformServiceProvider = Provider<SystemPlatformService>((ref) {
  return PigeonSystemPlatformService();
});

/// Real persisted application preferences (zero dead/unimplemented settings).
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

  Future<void> setAccentColor(AppAccentColor color) => _save(
        AppConstants.settingAccentColor,
        color.storageKey,
        (c) => c.copyWith(accentColor: color),
      );

  Future<void> setDefaultTabIndex(int index) => _save(
        AppConstants.settingDefaultTab,
        index.clamp(0, 4),
        (c) => c.copyWith(defaultTabIndex: index.clamp(0, 4)),
      );

  Future<void> setPhotoGridLevel(int level) => _save(
        AppConstants.settingPhotoGridLevel,
        level,
        (c) => c.copyWith(photoGridLevel: level),
      );

  Future<void> setVideoGridLevel(int level) => _save(
        AppConstants.settingVideoGridLevel,
        level,
        (c) => c.copyWith(videoGridLevel: level),
      );

  Future<void> setAnimationsEnabled(bool enabled) => _save(
        AppConstants.settingAnimationsEnabled,
        enabled,
        (c) => c.copyWith(animationsEnabled: enabled),
      );

  Future<void> setHapticsEnabled(bool enabled) => _save(
        AppConstants.settingHapticsEnabled,
        enabled,
        (c) => c.copyWith(hapticsEnabled: enabled),
      );

  Future<void> setLanguageCode(String code) => _save(
        AppConstants.settingLanguage,
        code,
        (c) => c.copyWith(languageCode: code),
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

  Future<void> setScanNotificationsEnabled(bool enabled) => _save(
        AppConstants.settingScanNotifications,
        enabled,
        (c) => c.copyWith(scanNotificationsEnabled: enabled),
      );

  Future<void> saveSyncWatermarks({
    required int completedAtMs,
    required int maxVideoGen,
    required int maxAudioGen,
    required int maxImageGen,
  }) async {
    final repo = ref.read(settingsRepositoryProvider);
    await repo.updateSetting(AppConstants.settingLastScanAtMs, completedAtMs);
    await repo.updateSetting(AppConstants.settingLastVideoGen, maxVideoGen);
    await repo.updateSetting(AppConstants.settingLastAudioGen, maxAudioGen);
    await repo.updateSetting(AppConstants.settingLastImageGen, maxImageGen);
    await repo.updateSetting(AppConstants.settingIndexVersion, AppConstants.indexVersion);
    final current = state.asData?.value ?? const AppPreferences();
    state = AsyncData(
      current.copyWith(
        lastScanAtMs: completedAtMs,
        lastVideoGen: maxVideoGen,
        lastAudioGen: maxAudioGen,
        lastImageGen: maxImageGen,
      ),
    );
  }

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

final activeThemePresetProvider = Provider<AppThemePreset>((ref) {
  return ref.watch(appPreferencesProvider).asData?.value.themePreset ?? AppThemePreset.system;
});

final activeAccentColorProvider = Provider<AppAccentColor>((ref) {
  return ref.watch(appPreferencesProvider).asData?.value.accentColor ?? AppAccentColor.phone;
});

final animationsEnabledProvider = Provider<bool>((ref) {
  return ref.watch(appPreferencesProvider).asData?.value.animationsEnabled ?? true;
});

final hapticsEnabledProvider = Provider<bool>((ref) {
  return ref.watch(appPreferencesProvider).asData?.value.hapticsEnabled ?? true;
});

/// Wallpaper accent from Android; refreshed when the app returns to the front.
final systemPaletteProvider = FutureProvider<SystemPalette?>((ref) {
  return ref.watch(deviceDiagnosticsServiceProvider).fetchSystemPalette();
});

/// Device diagnostics, read fresh from Android.
final deviceDiagnosticsProvider = FutureProvider<DeviceDiagnostics>((ref) {
  return ref.watch(deviceDiagnosticsServiceProvider).fetchDiagnostics();
});

/// Real runtime connectivity stream from Android ConnectivityManager.
final connectivityStreamProvider = StreamProvider<Map<String, bool>>((ref) {
  return ref.watch(systemPlatformServiceProvider).connectivityEvents;
});

/// Real cloud/casting configuration status (never faked).
final cloudConfigStatusProvider = FutureProvider<CloudConfigStatusDto>((ref) {
  return ref.watch(systemPlatformServiceProvider).getCloudConfigurationStatus();
});

extension PermissionEntryX on PermissionEntryDto {
  /// One of the permissions that lets the library read media files.
  bool get isMediaLibrary => category == 'Media' && key != 'media_location';

  bool get allowsReading =>
      status == PermissionStatusDto.granted || status == PermissionStatusDto.limitedAccess;
}

/// Real centralized permissions state refreshed automatically on resume & requests.
class PermissionsController extends AsyncNotifier<List<PermissionEntryDto>> {
  StreamSubscription<Object?>? _sub;

  @override
  Future<List<PermissionEntryDto>> build() async {
    final platform = ref.watch(systemPlatformServiceProvider);
    unawaited(_sub?.cancel() ?? Future<void>.value());
    _sub = platform.permissionEvents.listen((_) {
      unawaited(refresh());
    });
    ref.onDispose(() => unawaited(_sub?.cancel() ?? Future<void>.value()));
    return platform.getAllPermissionStatuses();
  }

  Future<void> refresh() async {
    final platform = ref.read(systemPlatformServiceProvider);
    try {
      final latest = await platform.getAllPermissionStatuses();
      state = AsyncData(latest);
      ref.invalidate(deviceDiagnosticsProvider);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<PermissionStatusDto> request(String key) async {
    final platform = ref.read(systemPlatformServiceProvider);
    final result = await platform.requestPermission(key);
    await refresh();
    return result;
  }

  /// Asks for videos, music and photos one after another, skipping any already
  /// allowed. Returns true when at least one kind of media can be read afterwards.
  Future<bool> requestAllMedia() async {
    final pending = (state.asData?.value ?? const <PermissionEntryDto>[])
        .where(
          (p) =>
              p.isMediaLibrary && !p.allowsReading && p.canRequestInApp &&
              p.status != PermissionStatusDto.notApplicable,
        )
        .map((p) => p.key)
        .toList(growable: false);
    for (final key in pending) {
      // An earlier answer can cover this one too: photos and videos share a prompt.
      if (byKey(key)?.allowsReading ?? false) continue;
      await request(key);
    }
    return state.asData?.value.any((p) => p.isMediaLibrary && p.allowsReading) ?? false;
  }

  PermissionEntryDto? byKey(String key) {
    final list = state.asData?.value;
    if (list == null) return null;
    for (final entry in list) {
      if (entry.key == key) return entry;
    }
    return null;
  }
}

final permissionsProvider =
    AsyncNotifierProvider<PermissionsController, List<PermissionEntryDto>>(
  PermissionsController.new,
);

/// Real MediaStore sync state derived strictly from native indexing work.
@immutable
class MediaSyncState {
  const MediaSyncState({
    this.isScanning = false,
    this.scannedCount = 0,
    this.totalCount = 0,
    this.phaseLabel = '',
    this.lastError,
    this.observerActive = false,
  });

  final bool isScanning;
  final int scannedCount;
  final int totalCount;
  final String phaseLabel;
  final String? lastError;
  final bool observerActive;

  double? get progress => totalCount > 0 ? (scannedCount / totalCount).clamp(0.0, 1.0) : null;

  MediaSyncState copyWith({
    bool? isScanning,
    int? scannedCount,
    int? totalCount,
    String? phaseLabel,
    String? lastError,
    bool clearError = false,
    bool? observerActive,
  }) {
    return MediaSyncState(
      isScanning: isScanning ?? this.isScanning,
      scannedCount: scannedCount ?? this.scannedCount,
      totalCount: totalCount ?? this.totalCount,
      phaseLabel: phaseLabel ?? this.phaseLabel,
      lastError: clearError ? null : (lastError ?? this.lastError),
      observerActive: observerActive ?? this.observerActive,
    );
  }
}

class MediaSyncController extends Notifier<MediaSyncState> {
  StreamSubscription<Map<Object?, Object?>>? _scanSub;
  StreamSubscription<Map<Object?, Object?>>? _changeSub;

  /// Handles scan events strictly one at a time, in the order Android sent them.
  Future<void> _eventQueue = Future<void>.value();
  bool _cancelRequested = false;
  bool _batchFailed = false;

  /// Something changed during a scan that had perhaps already passed it, such as music
  /// being allowed while the videos were read. One more scan follows this one.
  bool _scanAgain = false;
  Map<MediaType, int?> _requestedGens = const <MediaType, int?>{};
  Map<String, int>? _mediaAccess;

  @override
  MediaSyncState build() {
    final platform = ref.watch(systemPlatformServiceProvider);

    _scanSub?.cancel();
    _changeSub?.cancel();

    _scanSub = platform.scanEvents.listen((event) {
      _eventQueue = _eventQueue.then((_) => _handleScanEvent(event));
    });
    _changeSub = platform.mediaChangeEvents.listen((_) {
      // Real ContentObserver triggered — perform incremental MediaStore reconcile.
      unawaited(startIncrementalScan());
    });
    ref.listen(permissionsProvider, (_, next) => _onPermissionsChanged(next.asData?.value));

    ref.onDispose(() {
      unawaited(_scanSub?.cancel() ?? Future<void>.value());
      unawaited(_changeSub?.cancel() ?? Future<void>.value());
      unawaited(platform.stopMediaObserver());
    });

    unawaited(_activateObserver());
    return const MediaSyncState(observerActive: true);
  }

  Future<void> _activateObserver() async {
    try {
      await ref.read(systemPlatformServiceProvider).startMediaObserver();
    } catch (_) {
      state = state.copyWith(observerActive: false);
    }
  }

  /// Scans when media access was widened, including from Android system settings.
  void _onPermissionsChanged(List<PermissionEntryDto>? permissions) {
    if (permissions == null) return;
    final access = <String, int>{
      for (final p in permissions)
        if (p.category == 'Media' && p.key != 'media_location')
          p.key: switch (p.status) {
            PermissionStatusDto.granted => 2,
            PermissionStatusDto.limitedAccess => 1,
            _ => 0,
          },
    };
    final previous = _mediaAccess;
    _mediaAccess = access;
    if (previous == null) return; // First snapshot: the launch auto-scan covers it.

    final widened = access.entries.any((e) => e.value > (previous[e.key] ?? 0));
    final autoScan = ref.read(appPreferencesProvider).asData?.value.autoScanEnabled ?? true;
    if (widened && autoScan) unawaited(startIncrementalScan());
  }

  Future<void> startFullScan() => _triggerScan(incremental: false);
  Future<void> startIncrementalScan() => _triggerScan(incremental: true);

  Future<void> _triggerScan({required bool incremental}) async {
    if (state.isScanning) {
      _scanAgain = true;
      return;
    }
    _scanAgain = false;
    final prefs = ref.read(appPreferencesProvider).asData?.value ?? const AppPreferences();
    final platform = ref.read(systemPlatformServiceProvider);
    _cancelRequested = false;
    _batchFailed = false;
    _requestedGens = <MediaType, int?>{
      MediaType.video: incremental ? prefs.lastVideoGen : null,
      MediaType.audio: incremental ? prefs.lastAudioGen : null,
      MediaType.image: incremental ? prefs.lastImageGen : null,
    };
    state = state.copyWith(
      isScanning: true,
      scannedCount: 0,
      totalCount: 0,
      phaseLabel: 'Preparing scan…',
      clearError: true,
    );

    try {
      await platform.startScan(
        notifyProgress: prefs.scanNotificationsEnabled,
        lastVideoGen: _requestedGens[MediaType.video],
        lastAudioGen: _requestedGens[MediaType.audio],
        lastImageGen: _requestedGens[MediaType.image],
      );
    } catch (e) {
      state = state.copyWith(
        isScanning: false,
        phaseLabel: '',
        lastError: e.toString(),
      );
    }
  }

  /// Asks Android to stop. The scan only counts as finished once Android confirms,
  /// so batches still in flight cannot switch the scanning state back on.
  Future<void> cancelScan() async {
    if (!state.isScanning) return;
    _cancelRequested = true;
    await ref.read(systemPlatformServiceProvider).cancelScan();
  }

  Future<void> _handleScanEvent(Map<Object?, Object?> event) async {
    if (!ref.mounted) return;
    final logger = ref.read(appLoggerProvider);

    try {
      switch (event['type'] as String?) {
        case 'started':
          if (_cancelRequested) return;
          state = state.copyWith(
            isScanning: true,
            totalCount: (event['total'] as num?)?.toInt() ?? 0,
            scannedCount: 0,
            phaseLabel: 'Scanning…',
            clearError: true,
          );
        case 'batch':
          if (_cancelRequested) return;
          await _persistBatch(event);
        case 'completed':
          if (_cancelRequested) {
            state = state.copyWith(isScanning: false, phaseLabel: 'Cancelled');
            return;
          }
          await _completeScan(event);
        case 'cancelled':
          state = state.copyWith(isScanning: false, phaseLabel: 'Cancelled');
        case 'error':
          final msg = (event['message'] as String?) ?? 'MediaStore scan error';
          logger.warn('Scan error: $msg');
          state = state.copyWith(isScanning: false, phaseLabel: '', lastError: msg);
          if (_scanAgain && !_cancelRequested) await startIncrementalScan();
      }
    } catch (e, st) {
      logger.error('Failed to process scan event', e, st);
      if (!ref.mounted) return;
      state = state.copyWith(isScanning: false, phaseLabel: '', lastError: e.toString());
    }
  }

  Future<void> _persistBatch(Map<Object?, Object?> event) async {
    final rawList = (event['items'] as List<Object?>?) ?? const <Object?>[];
    final maps = rawList
        .whereType<Map<Object?, Object?>>()
        .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
        .toList(growable: false);
    try {
      await ref.read(mediaLibraryDaoProvider).upsertMediaBatch(maps);
    } catch (e, st) {
      // Keep saving later batches, but remember that this scan is incomplete.
      _batchFailed = true;
      if (!ref.mounted) return;
      ref.read(appLoggerProvider).error('Failed to persist scan batch', e, st);
    }
    if (!ref.mounted || _cancelRequested) return;
    state = state.copyWith(
      scannedCount: (event['scanned'] as num?)?.toInt() ?? state.scannedCount,
      totalCount: (event['total'] as num?)?.toInt() ?? state.totalCount,
      phaseLabel: (event['phase'] as String?) ?? 'Indexing…',
    );
  }

  Future<void> _completeScan(Map<Object?, Object?> event) async {
    Set<String> uris(String key) =>
        ((event[key] as List<Object?>?) ?? const <Object?>[]).whereType<String>().toSet();

    final unindexed = await ref.read(mediaLibraryDaoProvider).reconcileAfterScan(
          reconcileVideo: event['canReconcileVideo'] == true,
          reconcileAudio: event['canReconcileAudio'] == true,
          reconcileImages: event['canReconcileImages'] == true,
          presentVideoUris: uris('presentVideoUris'),
          presentAudioUris: uris('presentAudioUris'),
          presentImageUris: uris('presentImageUris'),
        );
    if (!ref.mounted) return;

    if (_batchFailed) {
      // Leave the watermarks alone so the next scan picks these files up again.
      state = state.copyWith(
        isScanning: false,
        phaseLabel: '',
        lastError: 'Some files could not be saved. Scan again to retry them.',
      );
      return;
    }

    // A zero watermark makes the next scan of that type a full one.
    int watermark(MediaType type, String key) =>
        unindexed.contains(type) ? 0 : (event[key] as num?)?.toInt() ?? 0;

    await ref.read(appPreferencesProvider.notifier).saveSyncWatermarks(
          completedAtMs:
              (event['completedAtMs'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
          maxVideoGen: watermark(MediaType.video, 'maxVideoGen'),
          maxAudioGen: watermark(MediaType.audio, 'maxAudioGen'),
          maxImageGen: watermark(MediaType.image, 'maxImageGen'),
        );
    if (!ref.mounted) return;
    state = state.copyWith(isScanning: false, phaseLabel: 'Up to date', clearError: true);

    // Only follow up on types that were scanned incrementally, or when asked to during
    // the scan, so this cannot loop.
    final skippedByWatermark = unindexed.any((t) => (_requestedGens[t] ?? 0) > 0);
    if ((skippedByWatermark || _scanAgain) && !_cancelRequested) await startIncrementalScan();
  }
}

final mediaSyncProvider =
    NotifierProvider<MediaSyncController, MediaSyncState>(MediaSyncController.new);

// ---------------------------------------------------------------------------
// Real reactive Drift database streams (zero mock data)
// ---------------------------------------------------------------------------

final indexedStorageTotalsProvider = StreamProvider<IndexedStorageTotals>((ref) {
  return ref.watch(mediaLibraryDaoProvider).watchStorageTotals();
});

final recentlyAddedFilesProvider = StreamProvider<List<MediaFileRow>>((ref) {
  return ref.watch(mediaLibraryDaoProvider).watchRecentlyAdded();
});

final favoriteFilesProvider = StreamProvider<List<MediaFileRow>>((ref) {
  return ref.watch(mediaLibraryDaoProvider).watchFavoriteFiles();
});

final playlistsStreamProvider = StreamProvider<List<PlaylistSummary>>((ref) {
  return ref.watch(mediaLibraryDaoProvider).watchPlaylistSummaries();
});

final albumsStreamProvider = StreamProvider<List<IndexedAlbumGroup>>((ref) {
  return ref.watch(mediaLibraryDaoProvider).watchAlbums();
});

final artistsStreamProvider = StreamProvider<List<IndexedArtistGroup>>((ref) {
  return ref.watch(mediaLibraryDaoProvider).watchArtists();
});

final genresStreamProvider = StreamProvider<List<String>>((ref) {
  return ref.watch(mediaLibraryDaoProvider).watchGenres();
});

final foldersByTypeProvider =
    StreamProvider.family<List<MediaFolderRow>, MediaType?>((ref, type) {
  return ref.watch(mediaLibraryDaoProvider).watchFolders(type: type);
});

/// Newest visible item in a folder, used as its cover.
final folderCoverProvider = StreamProvider.autoDispose
    .family<IndexedMediaItem?, ({MediaType type, String folderId})>((ref, key) {
  return ref
      .watch(mediaLibraryDaoProvider)
      .watchMediaPage(mediaType: key.type, folderId: key.folderId, limit: 1)
      .map((items) => items.firstOrNull);
});

final isFavoriteProvider = StreamProvider.autoDispose.family<bool, String>((ref, fileId) {
  return ref.watch(mediaLibraryDaoProvider).watchIsFavorite(fileId);
});

/// A folder or playlist that another screen (search, Browse) wants a tab to open.
@immutable
class LibraryTarget {
  const LibraryTarget({required this.type, required this.name, this.folderId, this.playlistId});

  final MediaType type;
  final String name;
  final String? folderId;
  final String? playlistId;
}

class LibraryTargetNotifier extends Notifier<LibraryTarget?> {
  @override
  LibraryTarget? build() => null;

  void open(LibraryTarget target) => state = target;

  /// Hands the target to the tab showing [type], once.
  LibraryTarget? take(MediaType type) {
    final target = state;
    if (target == null || target.type != type) return null;
    state = null;
    return target;
  }
}

final libraryTargetProvider =
    NotifierProvider<LibraryTargetNotifier, LibraryTarget?>(LibraryTargetNotifier.new);

final safFoldersProvider = FutureProvider<List<SafFolderDto>>((ref) {
  return ref.watch(systemPlatformServiceProvider).getGrantedSafFolders();
});

final thumbnailCacheSizeProvider = FutureProvider<int>((ref) {
  return ref.watch(systemPlatformServiceProvider).getThumbnailCacheSizeBytes();
});

@immutable
class ThumbnailRequest {
  const ThumbnailRequest({
    required this.contentUri,
    required this.mediaType,
    this.edgePx = 320,
  });

  final String contentUri;
  final String mediaType;
  final int edgePx;

  @override
  bool operator ==(Object other) =>
      other is ThumbnailRequest &&
      other.contentUri == contentUri &&
      other.mediaType == mediaType &&
      other.edgePx == edgePx;

  @override
  int get hashCode => Object.hash(contentUri, mediaType, edgePx);
}

final thumbnailPathProvider =
    FutureProvider.family<String?, ThumbnailRequest>((ref, req) async {
  final shown = ref.watch(shownThumbnailsProvider);
  final path = await ref.watch(systemPlatformServiceProvider).getThumbnailPath(
        contentUri: req.contentUri,
        mediaType: req.mediaType,
        widthPx: req.edgePx,
        heightPx: req.edgePx,
      );
  if (path != null) shown._remember(req.contentUri, path);
  return path;
});

/// The thumbnail last loaded for each file, in any size. Shown while another size loads.
class ShownThumbnails {
  static const int _limit = 800;
  final Map<String, String> _paths = <String, String>{};

  /// The small picture of every file in the galleries opened so far, so a tile has
  /// something to show the moment it is built. Only addresses, so thousands are fine.
  final Map<String, String> _small = <String, String>{};

  String? pathFor(String contentUri) => _paths[contentUri] ?? _small[contentUri];

  /// Looks up the small pictures of [uris] in one go.
  Future<void> findSmall(
    SystemPlatformService platform,
    Iterable<String> uris,
    String mediaType,
  ) async {
    final missing = [
      for (final uri in uris)
        if (!_small.containsKey(uri)) uri,
    ];
    if (missing.isEmpty) return;
    try {
      final paths = await platform.smallPicturePaths(missing, mediaType);
      for (final (i, path) in paths.indexed) {
        if (path != null) _small[missing[i]] = path;
      }
    } on Exception {
      // Each tile then asks for its own picture.
    }
  }

  void _remember(String contentUri, String path) {
    _paths.remove(contentUri);
    _paths[contentUri] = path;
    if (_paths.length > _limit) _paths.remove(_paths.keys.first);
  }
}

final shownThumbnailsProvider = Provider<ShownThumbnails>((_) => ShownThumbnails());
