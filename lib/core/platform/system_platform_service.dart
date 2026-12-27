import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'generated/system_api.g.dart';

/// Unified Dart wrapper around Kotlin `PermissionsHostApi`, `MediaLibraryHostApi`,
/// and real-time Android `EventChannel` streams.
abstract interface class SystemPlatformService {
  Future<List<PermissionEntryDto>> getAllPermissionStatuses();
  Future<PermissionStatusDto> requestPermission(String key);
  Future<void> openAppSettings();
  Future<void> openNotificationSettings();
  Future<void> openBatteryOptimizationSettings();

  Future<void> startScan({
    required bool notifyProgress,
    int? lastVideoGen,
    int? lastAudioGen,
    int? lastImageGen,
  });
  Future<void> cancelScan();
  Future<void> startMediaObserver();
  Future<void> stopMediaObserver();

  Future<String?> getThumbnailPath({
    required String contentUri,
    required String mediaType,
    int widthPx = 320,
    int heightPx = 320,
  });
  Future<List<String?>> smallPicturePaths(List<String> contentUris, String mediaType);
  Future<String?> getImagePreviewPath({
    required String contentUri,
    int maxEdgePx = 1920,
  });
  Future<ExifDataDto?> readImageExif(String contentUri);

  /// Saves the edited photo as a new one. Throws a [PlatformException] when it cannot.
  Future<String> savePhotoCopy({required String contentUri, required PhotoEditDto edit});
  Future<bool> isHdrPhoto(String contentUri);

  /// The photo drawn by Android itself, which can light bright parts beyond normal white.
  Widget hdrPhoto(String contentUri);
  Future<List<FaceBoxDto>> findFaces(String contentUri);
  Future<bool> openPhoneEditor({required String contentUri, required String mimeType});
  Future<int> getThumbnailCacheSizeBytes();
  Future<void> clearThumbnailCache();

  Future<bool> openWithSystem({required String contentUri, required String mimeType});
  Future<bool> shareContentUris({
    required List<String> uris,
    required String mimeType,
    String? title,
  });

  Future<SafFolderDto?> pickSafFolder();
  Future<List<SafFolderDto>> getGrantedSafFolders();
  Future<void> revokeSafFolder(String treeUri);
  Future<List<SafEntryDto>> listSafDirectory({
    required String treeUri,
    String? parentDocumentUri,
  });
  Future<bool> deleteMediaUris(List<String> contentUris);
  Future<bool> deleteSafDocument(String documentUri);
  Future<String?> renameSafDocument({required String documentUri, required String newName});
  Future<String?> createSafFolder({required String parentDocumentUri, required String name});
  Future<String?> copySafDocument({
    required String sourceUri,
    required String destinationFolderUri,
    required String displayName,
    required String mimeType,
  });
  Future<String?> moveSafDocument({
    required String sourceUri,
    required String destinationFolderUri,
    required String displayName,
    required String mimeType,
  });

  Future<CloudConfigStatusDto> getCloudConfigurationStatus();

  Stream<Map<Object?, Object?>> get scanEvents;
  Stream<Map<Object?, Object?>> get mediaChangeEvents;
  Stream<Object?> get permissionEvents;
  Stream<Map<String, bool>> get connectivityEvents;
}

class PigeonSystemPlatformService implements SystemPlatformService {
  PigeonSystemPlatformService({
    PermissionsHostApi? permissionsApi,
    MediaLibraryHostApi? mediaApi,
  })  : _permissionsApi = permissionsApi ?? PermissionsHostApi(),
        _mediaApi = mediaApi ?? MediaLibraryHostApi();

  final PermissionsHostApi _permissionsApi;
  final MediaLibraryHostApi _mediaApi;

  static const EventChannel _scanChannel =
      EventChannel('dev.personal.mediahub/media_scan_events');
  static const EventChannel _changeChannel =
      EventChannel('dev.personal.mediahub/media_change_events');
  static const EventChannel _permissionChannel =
      EventChannel('dev.personal.mediahub/permission_events');
  static const EventChannel _connectivityChannel =
      EventChannel('dev.personal.mediahub/connectivity_events');

  @override
  Future<List<PermissionEntryDto>> getAllPermissionStatuses() =>
      _permissionsApi.getAllPermissionStatuses();

  @override
  Future<PermissionStatusDto> requestPermission(String key) =>
      _permissionsApi.requestPermission(key);

  @override
  Future<void> openAppSettings() => _permissionsApi.openAppSettings();

  @override
  Future<void> openNotificationSettings() => _permissionsApi.openNotificationSettings();

  @override
  Future<void> openBatteryOptimizationSettings() =>
      _permissionsApi.openBatteryOptimizationSettings();

  @override
  Future<void> startScan({
    required bool notifyProgress,
    int? lastVideoGen,
    int? lastAudioGen,
    int? lastImageGen,
  }) =>
      _mediaApi.startScan(notifyProgress, lastVideoGen, lastAudioGen, lastImageGen);

  @override
  Future<void> cancelScan() => _mediaApi.cancelScan();

  @override
  Future<void> startMediaObserver() => _mediaApi.startMediaObserver();

  @override
  Future<void> stopMediaObserver() => _mediaApi.stopMediaObserver();

  @override
  Future<String?> getThumbnailPath({
    required String contentUri,
    required String mediaType,
    int widthPx = 320,
    int heightPx = 320,
  }) =>
      _mediaApi.getThumbnailPath(contentUri, mediaType, widthPx, heightPx);

  @override
  Future<List<String?>> smallPicturePaths(List<String> contentUris, String mediaType) =>
      _mediaApi.smallPicturePaths(contentUris, mediaType);

  @override
  Future<String?> getImagePreviewPath({
    required String contentUri,
    int maxEdgePx = 1920,
  }) =>
      _mediaApi.getImagePreviewPath(contentUri, maxEdgePx);

  @override
  Future<ExifDataDto?> readImageExif(String contentUri) =>
      _mediaApi.readImageExif(contentUri);

  @override
  Future<String> savePhotoCopy({required String contentUri, required PhotoEditDto edit}) =>
      _mediaApi.savePhotoCopy(contentUri, edit);

  @override
  Future<bool> isHdrPhoto(String contentUri) => _mediaApi.isHdrPhoto(contentUri);

  @override
  Widget hdrPhoto(String contentUri) {
    const viewType = 'dev.personal.mediahub/hdr_photo';
    return PlatformViewLink(
      viewType: viewType,
      surfaceFactory: (context, controller) => AndroidViewSurface(
        controller: controller as AndroidViewController,
        gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
      ),
      onCreatePlatformView: (params) {
        // The other ways copy the view into a normal picture, which loses the brightness.
        final controller = PlatformViewsService.initExpensiveAndroidView(
          id: params.id,
          viewType: viewType,
          layoutDirection: TextDirection.ltr,
          creationParams: contentUri,
          creationParamsCodec: const StandardMessageCodec(),
        )..addOnPlatformViewCreatedListener(params.onPlatformViewCreated);
        unawaited(controller.create());
        return controller;
      },
    );
  }

  @override
  Future<List<FaceBoxDto>> findFaces(String contentUri) => _mediaApi.findFaces(contentUri);

  @override
  Future<bool> openPhoneEditor({required String contentUri, required String mimeType}) =>
      _mediaApi.openPhoneEditor(contentUri, mimeType);

  @override
  Future<int> getThumbnailCacheSizeBytes() => _mediaApi.getThumbnailCacheSizeBytes();

  @override
  Future<void> clearThumbnailCache() => _mediaApi.clearThumbnailCache();

  @override
  Future<bool> openWithSystem({required String contentUri, required String mimeType}) =>
      _mediaApi.openWithSystem(contentUri, mimeType);

  @override
  Future<bool> shareContentUris({
    required List<String> uris,
    required String mimeType,
    String? title,
  }) =>
      _mediaApi.shareContentUris(uris, mimeType, title);

  @override
  Future<SafFolderDto?> pickSafFolder() => _mediaApi.pickSafFolder();

  @override
  Future<List<SafFolderDto>> getGrantedSafFolders() => _mediaApi.getGrantedSafFolders();

  @override
  Future<void> revokeSafFolder(String treeUri) => _mediaApi.revokeSafFolder(treeUri);

  @override
  Future<List<SafEntryDto>> listSafDirectory({
    required String treeUri,
    String? parentDocumentUri,
  }) =>
      _mediaApi.listSafDirectory(treeUri, parentDocumentUri);

  @override
  Future<bool> deleteMediaUris(List<String> contentUris) =>
      _mediaApi.deleteMediaUris(contentUris);

  @override
  Future<bool> deleteSafDocument(String documentUri) =>
      _mediaApi.deleteSafDocument(documentUri);

  @override
  Future<String?> renameSafDocument({required String documentUri, required String newName}) =>
      _mediaApi.renameSafDocument(documentUri, newName);

  @override
  Future<String?> createSafFolder({required String parentDocumentUri, required String name}) =>
      _mediaApi.createSafFolder(parentDocumentUri, name);

  @override
  Future<String?> copySafDocument({
    required String sourceUri,
    required String destinationFolderUri,
    required String displayName,
    required String mimeType,
  }) =>
      _mediaApi.copySafDocument(sourceUri, destinationFolderUri, displayName, mimeType);

  @override
  Future<String?> moveSafDocument({
    required String sourceUri,
    required String destinationFolderUri,
    required String displayName,
    required String mimeType,
  }) =>
      _mediaApi.moveSafDocument(sourceUri, destinationFolderUri, displayName, mimeType);

  @override
  Future<CloudConfigStatusDto> getCloudConfigurationStatus() =>
      _mediaApi.getCloudConfigurationStatus();

  @override
  Stream<Map<Object?, Object?>> get scanEvents =>
      _scanChannel.receiveBroadcastStream().where((e) => e is Map<Object?, Object?>).cast<Map<Object?, Object?>>();

  @override
  Stream<Map<Object?, Object?>> get mediaChangeEvents =>
      _changeChannel.receiveBroadcastStream().where((e) => e is Map<Object?, Object?>).cast<Map<Object?, Object?>>();

  @override
  Stream<Object?> get permissionEvents => _permissionChannel.receiveBroadcastStream();

  @override
  Stream<Map<String, bool>> get connectivityEvents =>
      _connectivityChannel.receiveBroadcastStream().map((event) {
        if (event is Map<Object?, Object?>) {
          return <String, bool>{
            'connected': event['connected'] == true,
            'wifi': event['wifi'] == true,
          };
        }
        return const <String, bool>{'connected': false, 'wifi': false};
      });
}
