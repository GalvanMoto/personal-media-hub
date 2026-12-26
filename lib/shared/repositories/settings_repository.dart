import 'dart:convert';

import '../../core/constants/app_constants.dart';
import '../../core/database/daos/foundation_dao.dart';
import '../../core/theme/app_theme.dart';

/// Repository abstraction separating UI/state from Drift persistence.
abstract interface class SettingsRepository {
  Stream<AppThemePreset> watchThemePreset();
  Future<AppThemePreset> getThemePreset();
  Future<void> setThemePreset(AppThemePreset preset);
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
    return _dao.upsertSetting(
      key: AppConstants.settingThemeMode,
      valueJson: jsonEncode(preset.storageKey),
    );
  }

  @override
  Future<int> getDatabaseSchemaVersion() => _dao.checkSchemaVersion();

  AppThemePreset _decodeThemePreset(String? valueJson) {
    if (valueJson == null) return AppThemePreset.dark;
    try {
      final decoded = jsonDecode(valueJson);
      return AppThemePreset.fromStorageKey(decoded is String ? decoded : null);
    } on FormatException {
      return AppThemePreset.dark;
    }
  }
}
