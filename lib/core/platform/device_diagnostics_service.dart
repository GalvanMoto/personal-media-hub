import '../../shared/models/device_diagnostics.dart';
import 'generated/device_diagnostics_api.g.dart';

abstract interface class DeviceDiagnosticsService {
  Future<DeviceDiagnostics> fetchDiagnostics();
}

class PigeonDeviceDiagnosticsService implements DeviceDiagnosticsService {
  PigeonDeviceDiagnosticsService([DeviceDiagnosticsHostApi? api])
      : _api = api ?? DeviceDiagnosticsHostApi();

  final DeviceDiagnosticsHostApi _api;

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
