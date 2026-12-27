import 'dart:async';

import 'package:flutter/material.dart';
import 'package:personal_media_hub/core/platform/generated/system_api.g.dart';
import 'package:personal_media_hub/core/platform/playback_platform.dart';

/// Stand-in for Android's player: does as it is told and reports back like the real one.
class TestPlayback implements PlaybackPlatform {
  final StreamController<Map<Object?, Object?>> _events =
      StreamController<Map<Object?, Object?>>.broadcast();

  List<PlayableItemDto> items = const [];
  int index = 0;
  int positionMs = 0;
  int durationMs = 3600000;
  bool playing = false;
  double speed = 1;
  RepeatModeDto repeat = RepeatModeDto.off;
  bool shuffle = false;

  /// Merged into every report, for files with extra tracks or problems.
  Map<Object?, Object?> extra = const {};
  final List<String> selectedTracks = [];

  PlayableItemDto? get item => items.elementAtOrNull(index);

  void report() {
    final current = item;
    if (current == null) return;
    _events.add({
      'type': 'state',
      'id': current.id,
      'index': index,
      'artist': null,
      'playing': playing,
      'buffering': false,
      'ended': false,
      'positionMs': positionMs,
      'durationMs': durationMs,
      'speed': speed,
      'repeatMode': repeat.index,
      'shuffle': shuffle,
      'videoWidth': current.isVideo ? 1920 : 0,
      'videoHeight': current.isVideo ? 1080 : 0,
      'audioTracks': const <Object?>[],
      'textTracks': const <Object?>[],
      'soundUnsupported': false,
      'pictureUnsupported': false,
      'error': null,
      ...extra,
    });
  }

  void showSubtitle(String text) => _events.add({'type': 'cues', 'text': text});

  void dispose() => unawaited(_events.close());

  @override
  Stream<Map<Object?, Object?>> get events => _events.stream;

  @override
  Future<void> attach() async {}

  @override
  Future<void> open(
    List<PlayableItemDto> items, {
    required int startIndex,
    required int startPositionMs,
  }) async {
    this.items = items;
    index = startIndex;
    positionMs = startPositionMs;
    playing = true;
    report();
  }

  @override
  Future<void> play() async {
    playing = true;
    report();
  }

  @override
  Future<void> pause() async {
    playing = false;
    report();
  }

  @override
  Future<void> seekTo(int positionMs) async {
    this.positionMs = positionMs;
    report();
  }

  @override
  Future<void> skipNext() => skipTo((index + 1).clamp(0, items.length - 1));

  @override
  Future<void> skipPrevious() => skipTo((index - 1).clamp(0, items.length - 1));

  @override
  Future<void> skipTo(int index) async {
    this.index = index;
    positionMs = 0;
    report();
  }

  @override
  Future<void> setSpeed(double speed) async {
    this.speed = speed;
    report();
  }

  @override
  Future<void> setRepeatMode(RepeatModeDto mode) async {
    repeat = mode;
    report();
  }

  @override
  Future<void> setShuffle(bool enabled) async {
    shuffle = enabled;
    report();
  }

  @override
  Future<void> selectTrack(String id) async => selectedTracks.add(id);

  @override
  Future<void> disableSubtitles() async => selectedTracks.add('off');

  @override
  Future<void> stop() async {
    items = const [];
    playing = false;
  }

  @override
  Widget videoSurface() => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFF35566B), Color(0xFFB07A4F)]),
        ),
      );
}
