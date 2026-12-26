import 'package:freezed_annotation/freezed_annotation.dart';

part 'device_diagnostics.freezed.dart';

/// Immutable domain model representing live Android hardware & OS capabilities.
@freezed
abstract class DeviceDiagnostics with _$DeviceDiagnostics {
  const factory DeviceDiagnostics({
    required String manufacturer,
    required String brand,
    required String model,
    required String device,
    required String androidVersion,
    required int apiLevel,
    required String securityPatch,
    String? colorOsVersion,
    required bool isOplusFamily,
    required List<String> supportedAbis,
    required int displayWidthPx,
    required int displayHeightPx,
    required double refreshRateHz,
    required List<String> supportedHdrTypes,
    required List<String> hardwareVideoDecoders,
    required List<String> hardwareAudioDecoders,
    required List<String> audioOutputs,
    required int storageTotalBytes,
    required int storageAvailableBytes,
    required bool isIgnoringBatteryOptimizations,
    required bool notificationsEnabled,
    required bool isNetworkConnected,
    required bool isWifiConnected,
    required Map<String, bool> permissionStatuses,
  }) = _DeviceDiagnostics;
}
