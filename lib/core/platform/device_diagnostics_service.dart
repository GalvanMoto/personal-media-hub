import 'dart:ui' show Color;

import '../../shared/models/device_diagnostics.dart';
import '../theme/app_theme.dart';
import 'generated/device_diagnostics_api.g.dart';

abstract interface class DeviceDiagnosticsService {
  Future<DeviceDiagnostics> fetchDiagnostics();

  /// The phone's wallpaper accent, or null when Android does not provide one.
  Future<SystemPalette?> fetchSystemPalette();
}

class PigeonDeviceDiagnosticsService implements DeviceDiagnosticsService {
  PigeonDeviceDiagnosticsService([DeviceDiagnosticsHostApi? api])
      : _api = api ?? DeviceDiagnosticsHostApi();

  final DeviceDiagnosticsHostApi _api;

  @override
  Future<SystemPalette?> fetchSystemPalette() async {
    final dto = await _api.getSystemPalette();
    if (dto == null) return null;
    return SystemPalette(
      darkAccent: Color(dto.accent200),
      onDarkAccent: Color(dto.accent900),
      darkContainer: Color(dto.accent800),
      lightAccent: Color(dto.accent600),
      lightContainer: Color(dto.accent100),
    );
  }

  @override
  Future<DeviceDiagnostics> fetchDiagnostics() async {
    final dto = await _api.getDeviceDiagnostics();
    return DeviceDiagnostics(
      manufacturer: dto.manufacturer,
      brand: dto.brand,
      model: dto.model,
      device: dto.device,
      androidVersion: dto.androidVersion,
      apiLevel: dto.apiLevel,
      securityPatch: dto.securityPatch,
      colorOsVersion: dto.colorOsVersion,
      isOplusFamily: dto.isOplusFamily,
      supportedAbis: dto.supportedAbis,
      displayWidthPx: dto.displayWidthPx,
      displayHeightPx: dto.displayHeightPx,
      refreshRateHz: dto.refreshRateHz,
      supportedHdrTypes: dto.supportedHdrTypes,
      hardwareVideoDecoders: dto.hardwareVideoDecoders,
      hardwareAudioDecoders: dto.hardwareAudioDecoders,
      audioOutputs: dto.audioOutputs,
      storageTotalBytes: dto.storageTotalBytes,
      storageAvailableBytes: dto.storageAvailableBytes,
      isIgnoringBatteryOptimizations: dto.isIgnoringBatteryOptimizations,
      notificationsEnabled: dto.notificationsEnabled,
      isNetworkConnected: dto.isNetworkConnected,
      isWifiConnected: dto.isWifiConnected,
      permissionStatuses: dto.permissionStatuses,
    );
  }
}
