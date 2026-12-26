import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/core/platform/generated/system_api.g.dart',
    dartOptions: DartOptions(),
    kotlinOut:
        'android/app/src/main/kotlin/dev/personal/mediahub/platform/SystemApi.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.personal.mediahub.platform',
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

  @async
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

  @async
  String? getThumbnailPath(
    String contentUri,
    String mediaType,
    int widthPx,
    int heightPx,
  );

  @async
  String? getImagePreviewPath(
    String contentUri,
    int maxEdgePx,
  );

  @async
  ExifDataDto? readImageExif(String contentUri);

  @async
  int getThumbnailCacheSizeBytes();

  @async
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

  @async
  SafFolderDto? pickSafFolder();

  List<SafFolderDto> getGrantedSafFolders();

  void revokeSafFolder(String treeUri);

  @async
  List<SafEntryDto> listSafDirectory(
    String treeUri,
    String? parentDocumentUri,
  );

  @async
  bool deleteMediaUris(List<String> contentUris);

  @async
  bool deleteSafDocument(String documentUri);

  @async
  String? renameSafDocument(
    String documentUri,
    String newName,
  );

  @async
  String? createSafFolder(
    String parentDocumentUri,
    String name,
  );

  @async
  String? copySafDocument(
    String sourceUri,
    String destinationFolderUri,
    String displayName,
    String mimeType,
  );

  @async
  String? moveSafDocument(
    String sourceUri,
    String destinationFolderUri,
    String displayName,
    String mimeType,
  );

  CloudConfigStatusDto getCloudConfigurationStatus();
}
