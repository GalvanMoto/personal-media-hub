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
  return ref.watch(appPreferencesProvider).asData?.value.themePreset ?? AppThemePreset.amoled;
});

final activeAccentColorProvider = Provider<AppAccentColor>((ref) {
  return ref.watch(appPreferencesProvider).asData?.value.accentColor ?? AppAccentColor.indigo;
});

final animationsEnabledProvider = Provider<bool>((ref) {
  return ref.watch(appPreferencesProvider).asData?.value.animationsEnabled ?? true;
});

final hapticsEnabledProvider = Provider<bool>((ref) {
  return ref.watch(appPreferencesProvider).asData?.value.hapticsEnabled ?? true;
});

/// Real Android Device Diagnostics snapshot.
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

/// Real centralized permissions state refreshed automatically on resume & requests.
class PermissionsController extends AsyncNotifier<List<PermissionEntryDto>> {
  StreamSubscription<Object?>? _sub;

  @override
  Future<List<PermissionEntryDto>> build() async {
    final platform = ref.watch(systemPlatformServiceProvider);
    _sub?.cancel();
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

  @override
  MediaSyncState build() {
    final platform = ref.watch(systemPlatformServiceProvider);

    _scanSub?.cancel();
    _changeSub?.cancel();

    _scanSub = platform.scanEvents.listen((event) {
      unawaited(_handleScanEvent(event));
    });
    _changeSub = platform.mediaChangeEvents.listen((_) {
      // Real ContentObserver triggered — perform incremental MediaStore reconcile.
      unawaited(startIncrementalScan());
    });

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

  Future<void> startFullScan() => _triggerScan(incremental: false);
  Future<void> startIncrementalScan() => _triggerScan(incremental: true);

  Future<void> _triggerScan({required bool incremental}) async {
    if (state.isScanning) return;
    final prefs = ref.read(appPreferencesProvider).asData?.value ?? const AppPreferences();
    final platform = ref.read(systemPlatformServiceProvider);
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
        lastVideoGen: incremental ? prefs.lastVideoGen : null,
        lastAudioGen: incremental ? prefs.lastAudioGen : null,
        lastImageGen: incremental ? prefs.lastImageGen : null,
      );
    } catch (e) {
      state = state.copyWith(
        isScanning: false,
        phaseLabel: '',
        lastError: e.toString(),
      );
    }
  }

  Future<void> cancelScan() async {
    await ref.read(systemPlatformServiceProvider).cancelScan();
    state = state.copyWith(isScanning: false, phaseLabel: 'Cancelled');
  }

  Future<void> _handleScanEvent(Map<Object?, Object?> event) async {
    final type = event['type'] as String?;
    final dao = ref.read(mediaLibraryDaoProvider);
    final logger = ref.read(appLoggerProvider);

    try {
      switch (type) {
        case 'started':
          state = state.copyWith(
            isScanning: true,
            totalCount: (event['total'] as num?)?.toInt() ?? 0,
            scannedCount: 0,
            phaseLabel: 'Scanning…',
            clearError: true,
          );
        case 'batch':
          final rawList = (event['items'] as List<Object?>?) ?? const <Object?>[];
          final maps = rawList
              .whereType<Map<Object?, Object?>>()
              .map(
                (m) => m.map((k, v) => MapEntry(k.toString(), v)),
              )
              .toList(growable: false);
          await dao.upsertMediaBatch(maps);
          state = state.copyWith(
            isScanning: true,
            scannedCount: (event['scanned'] as num?)?.toInt() ?? state.scannedCount,
            totalCount: (event['total'] as num?)?.toInt() ?? state.totalCount,
            phaseLabel: (event['phase'] as String?) ?? 'Indexing…',
          );
        case 'completed':
          final videoUris = ((event['presentVideoUris'] as List<Object?>?) ?? const <Object?>[])
              .whereType<String>()
              .toSet();
          final audioUris = ((event['presentAudioUris'] as List<Object?>?) ?? const <Object?>[])
              .whereType<String>()
              .toSet();
          final imageUris = ((event['presentImageUris'] as List<Object?>?) ?? const <Object?>[])
              .whereType<String>()
              .toSet();
          await dao.reconcileAfterScan(
            reconcileVideo: event['canReconcileVideo'] == true,
            reconcileAudio: event['canReconcileAudio'] == true,
            reconcileImages: event['canReconcileImages'] == true,
            presentVideoUris: videoUris,
            presentAudioUris: audioUris,
            presentImageUris: imageUris,
          );
          await ref.read(appPreferencesProvider.notifier).saveSyncWatermarks(
                completedAtMs:
                    (event['completedAtMs'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
                maxVideoGen: (event['maxVideoGen'] as num?)?.toInt() ?? 0,
                maxAudioGen: (event['maxAudioGen'] as num?)?.toInt() ?? 0,
                maxImageGen: (event['maxImageGen'] as num?)?.toInt() ?? 0,
              );
          state = state.copyWith(isScanning: false, phaseLabel: 'Up to date', clearError: true);
        case 'cancelled':
          state = state.copyWith(isScanning: false, phaseLabel: 'Cancelled');
        case 'error':
          final msg = (event['message'] as String?) ?? 'MediaStore scan error';
          logger.warn('Scan error: $msg');
          state = state.copyWith(isScanning: false, phaseLabel: '', lastError: msg);
      }
    } catch (e, st) {
      logger.error('Failed to persist scan batch', e, st);
      state = state.copyWith(isScanning: false, lastError: e.toString());
    }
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

final playlistsStreamProvider = StreamProvider<List<PlaylistRow>>((ref) {
  return ref.watch(mediaLibraryDaoProvider).watchPlaylists();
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
    FutureProvider.family<String?, ThumbnailRequest>((ref, req) {
  return ref.watch(systemPlatformServiceProvider).getThumbnailPath(
        contentUri: req.contentUri,
        mediaType: req.mediaType,
        widthPx: req.edgePx,
        heightPx: req.edgePx,
      );
});
