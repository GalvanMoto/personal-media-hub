import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/device_diagnostics.dart';
import '../../shared/repositories/settings_repository.dart';
import '../database/app_database.dart';
import '../database/daos/foundation_dao.dart';
import '../logging/app_logger.dart';
import '../network/dio_client.dart';
import '../platform/device_diagnostics_service.dart';
import '../theme/app_theme.dart';

/// Structured logger shared across core and features.
final appLoggerProvider = Provider<AppLogger>((ref) {
  return AppLogger();
});

/// Base HTTP client (no auth tokens injected at foundation stage).
final dioClientProvider = Provider<Dio>((ref) {
  final logger = ref.watch(appLoggerProvider);
  return createBaseDioClient(logger);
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

/// Live persisted theme preset (`Dark Charcoal` or `AMOLED Black`).
final themePresetProvider = StreamProvider<AppThemePreset>((ref) {
  return ref.watch(settingsRepositoryProvider).watchThemePreset();
});

/// Database schema integrity probe used on the Phase 1 foundation status screen.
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
