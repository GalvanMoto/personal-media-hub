import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/converters.dart';
import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/platform/playback_platform.dart';

final playbackPlatformProvider = Provider<PlaybackPlatform>((ref) => PigeonPlaybackPlatform());

/// The one player behind the video screen, the music screen and the mini player.
final playerProvider =
    NotifierProvider<PlayerController, PlayerSnapshot>(PlayerController.new);

/// Devices sound can go to. The player reports when one is connected or removed.
final audioOutputsProvider = FutureProvider.autoDispose<List<AudioOutputDto>>(
  (ref) => ref.watch(playbackPlatformProvider).audioOutputs(),
);

final isFavoriteProvider = StreamProvider.autoDispose.family<bool, String>(
  (ref, fileId) => ref.watch(mediaLibraryDaoProvider).watchIsFavorite(fileId),
);

@immutable
class PlayerItem {
  const PlayerItem({
    required this.uri,
    required this.title,
    required this.isVideo,
    this.fileId,
    this.artist,
    this.mimeType,
  });

  PlayerItem.fromFile(MediaFileRow file, {String? artist})
      : this(
          uri: file.contentUri,
          title: file.title,
          isVideo: file.mediaType == MediaType.video,
          fileId: file.id,
          artist: artist,
          mimeType: file.mimeType,
        );

  final String uri;
  final String title;
  final bool isVideo;

  /// Its place in the library. Files opened from a folder may not be in it.
  final String? fileId;
  final String? artist;
  final String? mimeType;

  /// What the player knows it by.
  String get id => fileId ?? uri;
}

@immutable
class PlayerTrack {
  const PlayerTrack({
    required this.id,
    required this.name,
    required this.selected,
    required this.supported,
  });

  final String id;
  final String name;
  final bool selected;
  final bool supported;
}

/// Why a file cannot be played.
enum PlayerProblem { missing, noAccess, unsupported, other }

@immutable
class PlayerSnapshot {
  const PlayerSnapshot({
    this.items = const [],
    this.index = 0,
    this.artist,
    this.playing = false,
    this.buffering = false,
    this.ended = false,
    this.position = Duration.zero,
    this.duration,
    this.speed = 1,
    this.repeat = RepeatModeDto.off,
    this.shuffle = false,
    this.aspectRatio,
    this.audioTracks = const [],
    this.textTracks = const [],
    this.soundUnsupported = false,
    this.pictureUnsupported = false,
    this.problem,
    this.subtitle = '',
  });

  final List<PlayerItem> items;
  final int index;

  /// The artist named in the file itself.
  final String? artist;
  final bool playing;
  final bool buffering;
  final bool ended;
  final Duration position;
  final Duration? duration;
  final double speed;
  final RepeatModeDto repeat;
  final bool shuffle;

  /// Width over height of the picture, once known.
  final double? aspectRatio;
  final List<PlayerTrack> audioTracks;
  final List<PlayerTrack> textTracks;
  final bool soundUnsupported;
  final bool pictureUnsupported;
  final PlayerProblem? problem;

  /// Subtitle text on screen now.
  final String subtitle;

  PlayerItem? get item => items.elementAtOrNull(index);

  PlayerSnapshot withSubtitle(String text) => PlayerSnapshot(
        items: items,
        index: index,
        artist: artist,
        playing: playing,
        buffering: buffering,
        ended: ended,
        position: position,
        duration: duration,
        speed: speed,
        repeat: repeat,
        shuffle: shuffle,
        aspectRatio: aspectRatio,
        audioTracks: audioTracks,
        textTracks: textTracks,
        soundUnsupported: soundUnsupported,
        pictureUnsupported: pictureUnsupported,
        problem: problem,
        subtitle: text,
      );
}

class PlayerController extends Notifier<PlayerSnapshot> {
  static const Duration _saveEvery = Duration(seconds: 5);

  /// Sound this long is a talk or an audiobook rather than a song, so its place is kept.
  static const Duration _longAudio = Duration(minutes: 20);

  Duration? _savedAt;

  PlaybackPlatform get _platform => ref.read(playbackPlatformProvider);

  @override
  PlayerSnapshot build() {
    final platform = ref.watch(playbackPlatformProvider);
    final events = platform.events.listen(_onEvent, onError: _report);
    ref.onDispose(() => unawaited(events.cancel()));
    unawaited(platform.attach().catchError(_report));
    return const PlayerSnapshot();
  }

  void _report(Object error) =>
      ref.read(appLoggerProvider).warn('Player: ${error.runtimeType}');

  /// Plays [items] from [index]. A file that was left part-way continues from there;
  /// returns where it started.
  Future<Duration> open(List<PlayerItem> items, {int index = 0}) async {
    unawaited(_save());
    final fileId = items[index].fileId;
    final start = fileId == null
        ? Duration.zero
        : await ref.read(mediaLibraryDaoProvider).resumePosition(fileId);
    if (!ref.mounted) return start;
    _savedAt = start;
    state = PlayerSnapshot(
      items: items,
      index: index,
      playing: true,
      buffering: true,
      position: start,
      repeat: state.repeat,
      shuffle: state.shuffle,
    );
    await _platform.open(
      [
        for (final item in items)
          PlayableItemDto(
            id: item.id,
            uri: item.uri,
            title: item.title,
            artist: item.artist,
            isVideo: item.isVideo,
          ),
      ],
      startIndex: index,
      startPositionMs: start.inMilliseconds,
    );
    return start;
  }

  Future<void> playPause() => state.playing ? _platform.pause() : _platform.play();
  Future<void> pause() => _platform.pause();
  Future<void> play() => _platform.play();
  Future<void> seekTo(Duration position) => _platform.seekTo(position.inMilliseconds);

  Future<void> seekBy(Duration offset) {
    final end = state.duration ?? state.position + offset;
    final target = state.position + offset;
    return seekTo(target < Duration.zero ? Duration.zero : (target > end ? end : target));
  }

  Future<void> next() => _platform.skipNext();
  Future<void> previous() => _platform.skipPrevious();
  Future<void> skipTo(int index) => _platform.skipTo(index);
  Future<void> setSpeed(double speed) => _platform.setSpeed(speed);
  Future<void> setShuffle(bool enabled) => _platform.setShuffle(enabled);
  Future<void> selectTrack(PlayerTrack track) => _platform.selectTrack(track.id);
  Future<void> disableSubtitles() => _platform.disableSubtitles();

  /// Plays on all devices in [ids] at once. None leaves the choice to Android.
  Future<void> chooseOutputs(Set<int> ids) async {
    await _platform.chooseAudioOutputs(ids.toList());
    if (ref.mounted) ref.invalidate(audioOutputsProvider);
  }

  Future<void> openBluetoothSharing() => _platform.openBluetoothSharing();

  Future<void> cycleRepeat() => _platform.setRepeatMode(
        switch (state.repeat) {
          RepeatModeDto.off => RepeatModeDto.all,
          RepeatModeDto.all => RepeatModeDto.one,
          RepeatModeDto.one => RepeatModeDto.off,
        },
      );

  Future<void> stop() async {
    if (!ref.mounted) return;
    unawaited(_save());
    state = PlayerSnapshot(repeat: state.repeat, shuffle: state.shuffle);
    await _platform.stop();
  }

  void _onEvent(Map<Object?, Object?> event) {
    switch (event['type']) {
      case 'queue':
        final items = event['items'];
        if (items is List) {
          state = PlayerSnapshot(
            items: [
              for (final i in items.whereType<Map<Object?, Object?>>())
                if (i['uri'] case final String uri)
                  PlayerItem(
                    uri: uri,
                    // Library files are known to the player by their library id.
                    fileId: i['id'] == uri ? null : i['id'] as String?,
                    title: i['title'] as String? ?? '',
                    artist: i['artist'] as String?,
                    isVideo: i['isVideo'] == true,
                  ),
            ],
          );
        }
      case 'cues':
        state = state.withSubtitle(event['text'] as String? ?? '');
      case 'outputs':
        ref.invalidate(audioOutputsProvider);
      case 'lost':
        unawaited(_save());
        state = const PlayerSnapshot();
      case 'state':
        _onState(event);
    }
  }

  void _onState(Map<Object?, Object?> e) {
    final index = e['index'] as int? ?? 0;
    // A late report about what was playing before.
    if (state.items.elementAtOrNull(index)?.id != e['id']) return;
    final before = state;
    final width = e['videoWidth'] as int? ?? 0;
    final height = e['videoHeight'] as int? ?? 0;
    final durationMs = e['durationMs'] as int?;
    state = PlayerSnapshot(
      items: before.items,
      index: index,
      artist: e['artist'] as String?,
      playing: e['playing'] == true,
      buffering: e['buffering'] == true,
      ended: e['ended'] == true,
      position: Duration(milliseconds: e['positionMs'] as int? ?? 0),
      duration: durationMs == null ? null : Duration(milliseconds: durationMs),
      speed: e['speed'] as double? ?? 1,
      repeat: switch (e['repeatMode']) {
        1 => RepeatModeDto.one,
        2 => RepeatModeDto.all,
        _ => RepeatModeDto.off,
      },
      shuffle: e['shuffle'] == true,
      aspectRatio: width > 0 && height > 0
          ? width / height
          : (index == before.index ? before.aspectRatio : null),
      audioTracks: _tracks(e['audioTracks']),
      textTracks: _tracks(e['textTracks']),
      soundUnsupported: e['soundUnsupported'] == true,
      pictureUnsupported: e['pictureUnsupported'] == true,
      problem: switch (e['error']) {
        null => null,
        'missing' => PlayerProblem.missing,
        'noAccess' => PlayerProblem.noAccess,
        'unsupported' => PlayerProblem.unsupported,
        _ => PlayerProblem.other,
      },
      subtitle: index == before.index ? before.subtitle : '',
    );
    if (index != before.index) _savedAt = null;
    final last = _savedAt;
    final paused = before.playing && !state.playing;
    if (paused || last == null || (state.position - last).abs() >= _saveEvery) {
      unawaited(_save());
    }
  }

  static List<PlayerTrack> _tracks(Object? raw) => [
        if (raw is List)
          for (final t in raw.whereType<Map<Object?, Object?>>())
            PlayerTrack(
              id: t['id'] as String? ?? '',
              name: t['name'] as String? ?? '',
              selected: t['selected'] == true,
              supported: t['supported'] == true,
            ),
      ];

  /// Remembers the place in the playing file.
  Future<void> _save() async {
    final item = state.item;
    final fileId = item?.fileId;
    final duration = state.duration;
    if (item == null || fileId == null || duration == null || state.problem != null) return;
    if (!item.isVideo && duration < _longAudio) return;
    _savedAt = state.position;
    try {
      await ref.read(mediaLibraryDaoProvider).savePlaybackPosition(
            fileId,
            position: state.ended ? duration : state.position,
            duration: duration,
          );
    } catch (error) {
      // The file may have left the library meanwhile. Playing goes on.
      if (ref.mounted) _report(error);
    }
  }
}
