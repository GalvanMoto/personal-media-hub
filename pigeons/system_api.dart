import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/core/platform/generated/system_api.g.dart',
    dartOptions: DartOptions(),
    kotlinOut:
        'android/app/src/main/kotlin/dev/personal/mediahub/platform/SystemApi.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.personal.mediahub.platform',
      // Shares the FlutterError class generated for device_diagnostics_api.dart.
      includeErrorClass: false,
    ),
  ),
)
enum PermissionStatusDto {
  granted,
  denied,
  permanentlyDenied,
  limitedAccess,
  restricted,
  notRequested,
  notApplicable,
}

class PermissionEntryDto {
  PermissionEntryDto({
    required this.key,
    required this.androidPermission,
    required this.category,
    required this.title,
    required this.rationale,
    required this.status,
    required this.canRequestInApp,
  });

  String key;
  String androidPermission;
  String category;
  String title;
  String rationale;
  PermissionStatusDto status;
  bool canRequestInApp;
}

class ExifDataDto {
  ExifDataDto({
    this.cameraMake,
    this.cameraModel,
    this.takenAtMs,
    this.iso,
    this.aperture,
    this.shutterSpeed,
    this.focalLengthMm,
    this.orientationDeg,
    this.colorSpace,
    this.gpsLatitude,
    this.gpsLongitude,
  });

  String? cameraMake;
  String? cameraModel;
  int? takenAtMs;
  int? iso;
  double? aperture;
  String? shutterSpeed;
  double? focalLengthMm;
  int? orientationDeg;
  String? colorSpace;
  double? gpsLatitude;
  double? gpsLongitude;
}

class SafFolderDto {
  SafFolderDto({
    required this.uri,
    required this.displayName,
    required this.canWrite,
    required this.persistedAtMs,
  });

  String uri;
  String displayName;
  bool canWrite;
  int persistedAtMs;
}

class SafEntryDto {
  SafEntryDto({
    required this.uri,
    required this.name,
    required this.mimeType,
    required this.isDirectory,
    required this.sizeBytes,
    required this.lastModifiedMs,
  });

  String uri;
  String name;
  String mimeType;
  bool isDirectory;
  int sizeBytes;
  int lastModifiedMs;
}

class CloudConfigStatusDto {
  CloudConfigStatusDto({
    required this.googleOAuthConfigured,
    required this.castSdkIntegrated,
    required this.message,
  });

  bool googleOAuthConfigured;
  bool castSdkIntegrated;
  String message;
}

@HostApi()
abstract class PermissionsHostApi {
  List<PermissionEntryDto> getAllPermissionStatuses();

  @asyncCallback
  PermissionStatusDto requestPermission(String permissionKey);

  void openAppSettings();

  void openNotificationSettings();

  void openBatteryOptimizationSettings();
}

@HostApi()
abstract class MediaLibraryHostApi {
  void startScan(
    bool notifyProgress,
    int? lastVideoGen,
    int? lastAudioGen,
    int? lastImageGen,
  );

  void cancelScan();

  void startMediaObserver();

  void stopMediaObserver();

  @asyncCallback
  String? getThumbnailPath(
    String contentUri,
    String mediaType,
    int widthPx,
    int heightPx,
  );

  @asyncCallback
  String? getImagePreviewPath(
    String contentUri,
    int maxEdgePx,
  );

  @asyncCallback
  ExifDataDto? readImageExif(String contentUri);

  @asyncCallback
  int getThumbnailCacheSizeBytes();

  @asyncCallback
  void clearThumbnailCache();

  bool openWithSystem(
    String contentUri,
    String mimeType,
  );

  bool shareContentUris(
    List<String> uris,
    String mimeType,
    String? title,
  );

  @asyncCallback
  SafFolderDto? pickSafFolder();

  List<SafFolderDto> getGrantedSafFolders();

  void revokeSafFolder(String treeUri);

  @asyncCallback
  List<SafEntryDto> listSafDirectory(
    String treeUri,
    String? parentDocumentUri,
  );

  @asyncCallback
  bool deleteMediaUris(List<String> contentUris);

  @asyncCallback
  bool deleteSafDocument(String documentUri);

  @asyncCallback
  String? renameSafDocument(
    String documentUri,
    String newName,
  );

  @asyncCallback
  String? createSafFolder(
    String parentDocumentUri,
    String name,
  );

  @asyncCallback
  String? copySafDocument(
    String sourceUri,
    String destinationFolderUri,
    String displayName,
    String mimeType,
  );

  @asyncCallback
  String? moveSafDocument(
    String sourceUri,
    String destinationFolderUri,
    String displayName,
    String mimeType,
  );

  CloudConfigStatusDto getCloudConfigurationStatus();
}
