import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/di/providers.dart';
import '../core/platform/generated/system_api.g.dart';
import '../core/router/app_routes.dart';
import '../features/player/application/player_controller.dart';
import 'widgets/action_sheets.dart';

/// Flows shared by every screen that lists media, so the same action always asks,
/// behaves and reports back the same way.

/// Android's permission for one kind of media on this phone. Before Android 13 a
/// single storage permission covers them all.
PermissionEntryDto? mediaPermission(List<PermissionEntryDto>? all, String key) => all
    ?.where(
      (p) =>
          (p.key == key || p.key == 'legacy_storage') &&
          p.status != PermissionStatusDto.notApplicable,
    )
    .firstOrNull;

/// Asks for one kind of media, or sends the user to Settings when Android will no
/// longer show the prompt. Scans once access is given.
Future<void> requestAccess(WidgetRef ref, PermissionEntryDto? permission) async {
  if (permission == null) return;
  if (!permission.canRequestInApp) {
    await ref.read(systemPlatformServiceProvider).openAppSettings();
    return;
  }
  final sync = ref.read(mediaSyncProvider.notifier);
  final status = await ref.read(permissionsProvider.notifier).request(permission.key);
  if (status == PermissionStatusDto.granted || status == PermissionStatusDto.limitedAccess) {
    await sync.startFullScan();
  }
}

/// First-run flow: asks for videos, music and photos in turn, then scans once.
Future<void> requestAllAccess(WidgetRef ref) async {
  final permissions = ref.read(permissionsProvider.notifier);
  final platform = ref.read(systemPlatformServiceProvider);
  final sync = ref.read(mediaSyncProvider.notifier);
  final canAsk = (ref.read(permissionsProvider).asData?.value ?? const <PermissionEntryDto>[])
      .any((p) => p.isMediaLibrary && !p.allowsReading && p.canRequestInApp);
  if (!canAsk) {
    await platform.openAppSettings();
    return;
  }
  if (await permissions.requestAllMedia()) await sync.startFullScan();
}

/// Plays a video or a song in the app, and hands any other file to one that can open
/// it. [title] names files that are not in the library. [showPlayer] opens the music
/// player too, for pages without the mini player.
Future<void> openMedia(
  BuildContext context,
  WidgetRef ref, {
  required String contentUri,
  required String mimeType,
  String? title,
  bool showPlayer = false,
}) async {
  final isVideo = mimeType.startsWith('video/');
  final isAudio = mimeType.startsWith('audio/') || mimeType == 'application/ogg';
  if (!isVideo && !isAudio) {
    await openInAnotherApp(context, ref, contentUri: contentUri, mimeType: mimeType);
    return;
  }
  final file = await ref.read(mediaLibraryDaoProvider).fileByContentUri(contentUri);
  if (!context.mounted) return;
  final item = file == null
      ? PlayerItem(
          uri: contentUri,
          title: title ?? (isVideo ? 'Video' : 'Audio'),
          isVideo: isVideo,
          mimeType: mimeType,
        )
      : PlayerItem.fromFile(file);
  if (item.isVideo) {
    unawaited(context.push(AppRoutes.videoPlayer, extra: item));
    return;
  }
  if (showPlayer) unawaited(context.push(AppRoutes.nowPlaying));
  await ref.read(playerProvider.notifier).open([item]);
}

Future<void> openInAnotherApp(
  BuildContext context,
  WidgetRef ref, {
  required String contentUri,
  required String mimeType,
}) async {
  final opened = await ref
      .read(systemPlatformServiceProvider)
      .openWithSystem(contentUri: contentUri, mimeType: mimeType);
  if (!opened && context.mounted) {
    showMessage(context, 'No app on this phone can open this file.');
  }
}

Future<void> shareMedia(
  BuildContext context,
  WidgetRef ref, {
  required List<String> uris,
  required String mimeType,
}) async {
  final shared = await ref
      .read(systemPlatformServiceProvider)
      .shareContentUris(uris: uris, mimeType: mimeType, title: 'Share');
  if (!shared && context.mounted) showMessage(context, "Couldn't open sharing.");
}

/// Deletes from the phone. Android 11 and later show their own confirmation, so this
/// only asks on older versions. Returns whether the files are gone.
Future<bool> deleteMedia(
  BuildContext context,
  WidgetRef ref, {
  required List<String> uris,
  required String singular,
  required String plural,
}) async {
  final what = uris.length == 1 ? '1 $singular' : '${uris.length} $plural';
  final apiLevel = ref.read(deviceDiagnosticsProvider).asData?.value.apiLevel ?? 0;
  final platform = ref.read(systemPlatformServiceProvider);
  final dao = ref.read(mediaLibraryDaoProvider);
  final sync = ref.read(mediaSyncProvider.notifier);
  if (apiLevel < 30) {
    final confirmed = await confirmAction(
      context,
      title: 'Delete $what?',
      message: 'This removes ${uris.length == 1 ? 'it' : 'them'} from your phone for good.',
      actionLabel: 'Delete',
    );
    if (!confirmed) return false;
  }
  final deleted = await platform.deleteMediaUris(uris);
  if (deleted) {
    await dao.markContentUrisMissing(uris);
    unawaited(sync.startIncrementalScan());
  }
  if (context.mounted) showMessage(context, deleted ? 'Deleted $what' : 'Nothing was deleted');
  return deleted;
}

Future<void> toggleFavorite(BuildContext context, WidgetRef ref, String fileId) async {
  final dao = ref.read(mediaLibraryDaoProvider);
  final isFavorite = await dao.toggleFavorite(fileId);
  if (context.mounted) {
    showMessage(
      context,
      isFavorite ? 'Added to favorites' : 'Removed from favorites',
      actionLabel: 'Undo',
      onAction: () => unawaited(dao.toggleFavorite(fileId)),
    );
  }
}

/// Creates a playlist after asking for its name. Returns null when cancelled.
Future<({String id, String name})?> createPlaylist(BuildContext context, WidgetRef ref) async {
  final dao = ref.read(mediaLibraryDaoProvider);
  final name = await promptForName(
    context,
    title: 'New playlist',
    label: 'Name',
    actionLabel: 'Create',
  );
  if (name == null) return null;
  return (id: await dao.createPlaylist(name: name, kind: 'audio'), name: name);
}

/// Adds songs to a playlist the user picks or creates. Returns whether it happened.
Future<bool> addSongsToPlaylist(
  BuildContext context,
  WidgetRef ref,
  List<String> fileIds, {
  ({String id, String name})? playlist,
}) async {
  final dao = ref.read(mediaLibraryDaoProvider);
  var target = playlist;
  if (target == null) {
    final playlists = await dao.watchPlaylistSummaries().first;
    if (!context.mounted) return false;
    if (playlists.isEmpty) {
      target = await createPlaylist(context, ref);
    } else {
      final picked = await showPlaylistSheet(context, playlists);
      if (picked == null || !context.mounted) return false;
      target = picked.isNew
          ? await createPlaylist(context, ref)
          : (id: picked.id, name: picked.name);
    }
  }
  if (target == null) return false;

  final added = await dao.addToPlaylist(target.id, fileIds);
  if (context.mounted) {
    showMessage(
      context,
      switch (added) {
        0 => 'Already in ${target.name}',
        1 => 'Added to ${target.name}',
        _ => 'Added $added songs to ${target.name}',
      },
    );
  }
  return true;
}
