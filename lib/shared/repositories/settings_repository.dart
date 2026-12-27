import 'dart:convert';

import '../../core/constants/app_constants.dart';
import '../../core/database/daos/foundation_dao.dart';
import '../../core/theme/app_theme.dart';
import '../models/app_preferences.dart';

abstract interface class SettingsRepository {
  Stream<AppThemePreset> watchThemePreset();
  Future<AppThemePreset> getThemePreset();
  Future<void> setThemePreset(AppThemePreset preset);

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

    final recentRaw = await read<List<dynamic>>(AppConstants.settingRecentSearches);
    final recent = recentRaw == null
        ? const <String>[]
        : recentRaw.whereType<String>().take(AppConstants.maxRecentSearches).toList();

    final indexed = await read<int>(AppConstants.settingIndexVersion) == AppConstants.indexVersion;

    return AppPreferences(
      themePreset: AppThemePreset.fromStorageKey(await read<String>(AppConstants.settingThemeMode)),
      accentColor: AppAccentColor.fromStorageKey(await read<String>(AppConstants.settingAccentColor)),
      defaultTabIndex: (await read<int>(AppConstants.settingDefaultTab) ?? 0).clamp(0, 4),
      photoGridLevel: (await read<int>(AppConstants.settingPhotoGridLevel) ?? 2).clamp(0, 4),
      videoGridLevel: (await read<int>(AppConstants.settingVideoGridLevel) ?? 0).clamp(0, 4),
      animationsEnabled: await read<bool>(AppConstants.settingAnimationsEnabled) ?? true,
      hapticsEnabled: await read<bool>(AppConstants.settingHapticsEnabled) ?? true,
      languageCode: await read<String>(AppConstants.settingLanguage) ?? 'system',
      autoScanEnabled: await read<bool>(AppConstants.settingLibraryAutoScan) ?? true,
      thumbnailQuality: await read<String>(AppConstants.settingLibraryThumbQuality) ?? 'balanced',
      scanNotificationsEnabled:
          await read<bool>(AppConstants.settingScanNotifications) ?? true,
      lastScanAtMs: await read<int>(AppConstants.settingLastScanAtMs),
      lastVideoGen: indexed ? await read<int>(AppConstants.settingLastVideoGen) : null,
      lastAudioGen: indexed ? await read<int>(AppConstants.settingLastAudioGen) : null,
      lastImageGen: indexed ? await read<int>(AppConstants.settingLastImageGen) : null,
      recentSearches: recent,
    );
  }

  @override
  Future<void> updateSetting(String key, Object value) {
    return _dao.upsertSetting(key: key, valueJson: jsonEncode(value));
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
    if (valueJson == null) return AppThemePreset.system;
    try {
      final decoded = jsonDecode(valueJson);
      return AppThemePreset.fromStorageKey(decoded is String ? decoded : null);
    } on FormatException {
      return AppThemePreset.system;
    }
  }
}
