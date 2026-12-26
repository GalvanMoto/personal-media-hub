import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/core/platform/generated/device_diagnostics_api.g.dart',
    dartOptions: DartOptions(),
    kotlinOut:
        'android/app/src/main/kotlin/dev/personal/mediahub/platform/DeviceDiagnosticsApi.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.personal.mediahub.platform',
    ),
  ),
)
class DeviceDiagnosticsDto {
  DeviceDiagnosticsDto({
    required this.manufacturer,
    required this.brand,
    required this.model,
    required this.device,
    required this.androidVersion,
    required this.apiLevel,
    required this.securityPatch,
    this.colorOsVersion,
    required this.isOplusFamily,
    required this.supportedAbis,
    required this.displayWidthPx,
    required this.displayHeightPx,
    required this.refreshRateHz,
    required this.supportedHdrTypes,
    required this.hardwareVideoDecoders,
    required this.hardwareAudioDecoders,
    required this.audioOutputs,
    required this.storageTotalBytes,
    required this.storageAvailableBytes,
    required this.isIgnoringBatteryOptimizations,
    required this.notificationsEnabled,
    required this.isNetworkConnected,
    required this.isWifiConnected,
    required this.permissionStatuses,
  });

  String manufacturer;
  String brand;
  String model;
  String device;
  String androidVersion;
  int apiLevel;
  String securityPatch;
  String? colorOsVersion;
  bool isOplusFamily;
  List<String> supportedAbis;
  int displayWidthPx;
  int displayHeightPx;
  double refreshRateHz;
  List<String> supportedHdrTypes;
  List<String> hardwareVideoDecoders;
  List<String> hardwareAudioDecoders;
  List<String> audioOutputs;
  int storageTotalBytes;
  int storageAvailableBytes;
  bool isIgnoringBatteryOptimizations;
  bool notificationsEnabled;
  bool isNetworkConnected;
  bool isWifiConnected;
  Map<String, bool> permissionStatuses;
}

@HostApi()
abstract class DeviceDiagnosticsHostApi {
  DeviceDiagnosticsDto getDeviceDiagnostics();
}
