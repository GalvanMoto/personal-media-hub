import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'generated/system_api.g.dart';

/// Android's media player, as the rest of the app sees it.
abstract interface class PlaybackPlatform {
  /// What the player is doing: `queue`, `state`, `cues` and `lost` events.
  Stream<Map<Object?, Object?>> get events;

  /// Reports music that kept playing while the app was closed.
  Future<void> attach();
  Future<void> open(
    List<PlayableItemDto> items, {
    required int startIndex,
    required int startPositionMs,
  });
  Future<void> play();
  Future<void> pause();
  Future<void> seekTo(int positionMs);
  Future<void> skipNext();
  Future<void> skipPrevious();
  Future<void> skipTo(int index);
  Future<void> setSpeed(double speed);
  Future<void> setRepeatMode(RepeatModeDto mode);
  Future<void> setShuffle(bool enabled);
  Future<void> selectTrack(String id);
  Future<void> disableSubtitles();
  Future<void> stop();

  /// Devices sound can go to now. An `outputs` event tells when they change.
  Future<List<AudioOutputDto>> audioOutputs();
  Future<void> chooseAudioOutputs(List<int> ids);
  Future<void> openBluetoothSharing();

  /// Where the picture of the playing video appears.
  Widget videoSurface();
}

class PigeonPlaybackPlatform implements PlaybackPlatform {
  final PlaybackHostApi _api = PlaybackHostApi();

  static const EventChannel _events = EventChannel('dev.personal.mediahub/playback_events');
  static const String _surfaceType = 'dev.personal.mediahub/video_surface';

  @override
  Stream<Map<Object?, Object?>> get events => _events
      .receiveBroadcastStream()
      .where((e) => e is Map<Object?, Object?>)
      .cast<Map<Object?, Object?>>();

  @override
  Future<void> attach() => _api.attach();

  @override
  Future<void> open(
    List<PlayableItemDto> items, {
    required int startIndex,
    required int startPositionMs,
  }) =>
      _api.open(items, startIndex, startPositionMs);

  @override
  Future<void> play() => _api.play();

  @override
  Future<void> pause() => _api.pause();

  @override
  Future<void> seekTo(int positionMs) => _api.seekTo(positionMs);

  @override
  Future<void> skipNext() => _api.skipNext();

  @override
  Future<void> skipPrevious() => _api.skipPrevious();

  @override
  Future<void> skipTo(int index) => _api.skipTo(index);

  @override
  Future<void> setSpeed(double speed) => _api.setSpeed(speed);

  @override
  Future<void> setRepeatMode(RepeatModeDto mode) => _api.setRepeatMode(mode);

  @override
  Future<void> setShuffle(bool enabled) => _api.setShuffle(enabled);

  @override
  Future<void> selectTrack(String id) => _api.selectTrack(id);

  @override
  Future<void> disableSubtitles() => _api.disableSubtitles();

  @override
  Future<void> stop() => _api.stop();

  @override
  Future<List<AudioOutputDto>> audioOutputs() => _api.audioOutputs();

  @override
  Future<void> chooseAudioOutputs(List<int> ids) => _api.chooseAudioOutputs(ids);

  @override
  Future<void> openBluetoothSharing() => _api.openBluetoothSharing();

  /// A real SurfaceView in the window. The cheaper ways of embedding a view copy the
  /// picture through a texture, which loses HDR.
  @override
  Widget videoSurface() => PlatformViewLink(
        viewType: _surfaceType,
        surfaceFactory: (context, controller) => AndroidViewSurface(
          controller: controller as AndroidViewController,
          gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
          hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        ),
        onCreatePlatformView: (params) {
          final controller = PlatformViewsService.initExpensiveAndroidView(
            id: params.id,
            viewType: _surfaceType,
            layoutDirection: TextDirection.ltr,
            onFocus: () => params.onFocusChanged(true),
          )..addOnPlatformViewCreatedListener(params.onPlatformViewCreated);
          controller.create();
          return controller;
        },
      );
}
