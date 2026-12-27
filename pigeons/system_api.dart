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

class PhotoEditDto {
  PhotoEditDto({
    required this.matrix,
    required this.cropLeft,
    required this.cropTop,
    required this.cropWidth,
    required this.cropHeight,
    required this.turns,
    required this.mirrored,
    required this.vignette,
    required this.grain,
    required this.straighten,
    required this.tone,
    required this.frame,
    required this.frameColor,
    this.ontoPhoto,
    this.overPhoto,
  });

  /// Rows of red, green, blue, alpha and offset.
  List<double> matrix;
  double cropLeft;
  double cropTop;
  double cropWidth;
  double cropHeight;
  int turns;
  bool mirrored;
  double vignette;
  double grain;

  /// Degrees clockwise.
  double straighten;

  /// Highlights, shadows, vibrance, sharpness and three numbers for each of eight colours.
  /// Empty for none.
  List<double> tone;

  /// Left, top, right and bottom margin as fractions of the photo's shortest side.
  List<double> frame;
  int frameColor;

  /// PNG laid on the photo before its colours change, and one laid over the finished one.
  Uint8List? ontoPhoto;
  Uint8List? overPhoto;
}

/// A face as fractions of the photo.
class FaceBoxDto {
  FaceBoxDto({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  double left;
  double top;
  double width;
  double height;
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

  /// Where the small picture of each file is, or null for those not made yet.
  @asyncCallback
  List<String?> smallPicturePaths(List<String> contentUris, String mediaType);

  @asyncCallback
  String? getImagePreviewPath(
    String contentUri,
    int maxEdgePx,
  );

  @asyncCallback
  ExifDataDto? readImageExif(String contentUri);

  /// Saves the edited photo as a new one and returns its address.
  @asyncCallback
  String savePhotoCopy(String contentUri, PhotoEditDto edit);

  /// Whether the photo has parts that can glow brighter, and this screen can show them.
  @asyncCallback
  bool isHdrPhoto(String contentUri);

  @asyncCallback
  List<FaceBoxDto> findFaces(String contentUri);

  bool openPhoneEditor(String contentUri, String mimeType);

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

enum RepeatModeDto { off, one, all }

class PlayableItemDto {
  PlayableItemDto({
    required this.id,
    required this.uri,
    required this.title,
    required this.artist,
    required this.isVideo,
  });

  String id;
  String uri;
  String title;
  String? artist;
  bool isVideo;
}

enum AudioOutputKindDto { speaker, wired, bluetooth, other }

/// A device that sound can come out of.
class AudioOutputDto {
  AudioOutputDto({
    required this.id,
    required this.name,
    required this.kind,
    required this.selected,
  });

  final int id;
  final String name;
  final AudioOutputKindDto kind;
  final bool selected;
}

/// Controls the player. What it does comes back on the playback event channel.
@HostApi()
abstract class PlaybackHostApi {
  /// Reports music that kept playing while the app was closed.
  void attach();

  void open(List<PlayableItemDto> items, int startIndex, int startPositionMs);
  void play();
  void pause();
  void seekTo(int positionMs);
  void skipNext();
  void skipPrevious();
  void skipTo(int index);
  void setSpeed(double speed);
  void setRepeatMode(RepeatModeDto mode);
  void setShuffle(bool enabled);
  void selectTrack(String id);
  void disableSubtitles();
  void stop();

  List<AudioOutputDto> audioOutputs();

  /// Plays to all of these at once. None leaves the choice to Android.
  void chooseAudioOutputs(List<int> ids);

  /// Android's own page for two Bluetooth devices.
  void openBluetoothSharing();
}
