import 'dart:convert';

import '../../core/constants/app_constants.dart';
import '../../core/database/daos/foundation_dao.dart';
import '../../core/theme/app_theme.dart';
import '../models/app_preferences.dart';

/// Repository abstraction separating UI/state from Drift persistence.
abstract interface class SettingsRepository {
  Stream<AppThemePreset> watchThemePreset();
  Future<AppThemePreset> getThemePreset();
  Future<void> setThemePreset(AppThemePreset preset);

  Stream<AppPreferences> watchPreferences();
  Future<AppPreferences> loadPreferences();
  Future<void> updateSetting(String key, Object value);
  Future<void> addRecentSearch(String query);
  Future<void> clearRecentSearches();

  Future<int> getDatabaseSchemaVersion();
}

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._dao);

  final FoundationDao _dao;

  @override
  Stream<AppThemePreset> watchThemePreset() {
    return _dao.watchSetting(AppConstants.settingThemeMode).map(_decodeThemePreset);
  }

  @override
  Future<AppThemePreset> getThemePreset() async {
    final raw = await _dao.readSetting(AppConstants.settingThemeMode);
    return _decodeThemePreset(raw);
  }

  @override
  Future<void> setThemePreset(AppThemePreset preset) {
    return updateSetting(AppConstants.settingThemeMode, preset.storageKey);
  }

  @override
  Stream<AppPreferences> watchPreferences() async* {
    yield await loadPreferences();
    await for (final _ in _dao.watchSetting(AppConstants.settingThemeMode)) {
      yield await loadPreferences();
    }
  }

  @override
  Future<AppPreferences> loadPreferences() async {
    Future<T?> read<T>(String key) async {
      final raw = await _dao.readSetting(key);
      if (raw == null) return null;
      try {
        final decoded = jsonDecode(raw);
        return decoded is T ? decoded : null;
      } on FormatException {
        return null;
      }
    }

    final themeRaw = await read<String>(AppConstants.settingThemeMode);
    final recentRaw = await read<List<dynamic>>(AppConstants.settingRecentSearches);
    final recent = recentRaw == null
        ? const <String>[]
        : recentRaw.whereType<String>().take(AppConstants.maxRecentSearches).toList();

    return AppPreferences(
      themePreset: AppThemePreset.fromStorageKey(themeRaw),
      defaultTabIndex: (await read<int>(AppConstants.settingDefaultTab) ?? 0).clamp(0, 4),
      animationsEnabled: await read<bool>(AppConstants.settingAnimationsEnabled) ?? true,
      languageCode: await read<String>(AppConstants.settingLanguage) ?? 'system',
      previewDataEnabled: await read<bool>(AppConstants.settingPreviewData) ?? false,
      defaultVideoSpeed:
          ((await read<num>(AppConstants.settingVideoSpeed))?.toDouble() ?? 1.0)
              .clamp(0.25, 4.0),
      videoGesturesEnabled: await read<bool>(AppConstants.settingVideoGestures) ?? true,
      defaultZoomMode: await read<String>(AppConstants.settingVideoZoom) ?? 'fit',
      resumePlaybackEnabled: await read<bool>(AppConstants.settingVideoResume) ?? true,
      subtitlesEnabled: await read<bool>(AppConstants.settingVideoSubtitles) ?? true,
      subtitleSize: await read<String>(AppConstants.settingVideoSubtitleSize) ?? 'medium',
      decoderPreference: await read<String>(AppConstants.settingVideoDecoder) ?? 'auto',
      audioCrossfadeSeconds:
          (await read<int>(AppConstants.settingAudioCrossfade) ?? 0).clamp(0, 12),
      backgroundPlaybackEnabled: await read<bool>(AppConstants.settingAudioBackground) ?? true,
      sleepTimerMinutes: (await read<int>(AppConstants.settingAudioSleepTimer) ?? 0).clamp(0, 180),
      autoScanEnabled: await read<bool>(AppConstants.settingLibraryAutoScan) ?? true,
      thumbnailQuality: await read<String>(AppConstants.settingLibraryThumbQuality) ?? 'balanced',
      castAutoDiscoverEnabled: await read<bool>(AppConstants.settingCastAutoDiscover) ?? false,
      defaultCastProtocol: await read<String>(AppConstants.settingCastDefaultProtocol) ?? 'auto',
      recentSearches: recent,
    );
  }

  @override
  Future<void> updateSetting(String key, Object value) {
    return _dao.upsertSetting(
      key: key,
      valueJson: jsonEncode(value),
    );
  }

  @override
  Future<void> addRecentSearch(String query) async {
    final normalized = query.trim();
    if (normalized.isEmpty) return;
    final current = (await loadPreferences()).recentSearches;
    final updated = <String>[
      normalized,
      ...current.where((item) => item.toLowerCase() != normalized.toLowerCase()),
    ].take(AppConstants.maxRecentSearches).toList(growable: false);
    await updateSetting(AppConstants.settingRecentSearches, updated);
  }

  @override
  Future<void> clearRecentSearches() {
    return updateSetting(AppConstants.settingRecentSearches, const <String>[]);
  }

  @override
  Future<int> getDatabaseSchemaVersion() => _dao.checkSchemaVersion();

  AppThemePreset _decodeThemePreset(String? valueJson) {
    if (valueJson == null) return AppThemePreset.amoled;
    try {
      final decoded = jsonDecode(valueJson);
      return AppThemePreset.fromStorageKey(decoded is String ? decoded : null);
    } on FormatException {
      return AppThemePreset.amoled;
    }
  }
}
