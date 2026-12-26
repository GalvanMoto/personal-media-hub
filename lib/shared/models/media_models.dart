import 'package:flutter/material.dart';

import '../../core/database/converters.dart';

/// Lightweight tonal palette for procedural artwork (avoids bundling sample raster images).
@immutable
class ArtworkTone {
  const ArtworkTone({
    required this.start,
    required this.end,
    required this.accent,
    required this.symbol,
  });

  final Color start;
  final Color end;
  final Color accent;
  final IconData symbol;
}

@immutable
class VideoEntry {
  const VideoEntry({
    required this.id,
    required this.title,
    required this.folderName,
    required this.extension,
    required this.duration,
    required this.sizeBytes,
    required this.dateAdded,
    required this.dateModified,
    required this.artwork,
    this.resolution,
    this.hdrTag,
    this.progress = 0.0,
    this.isFavorite = false,
    this.isPreview = false,
  });

  final String id;
  final String title;
  final String folderName;
  final String extension;
  final Duration duration;
  final int sizeBytes;
  final DateTime dateAdded;
  final DateTime dateModified;
  final ArtworkTone artwork;
  final String? resolution;
  final String? hdrTag;
  final double progress;
  final bool isFavorite;
  final bool isPreview;

  bool get hasResumeProgress => progress > 0.02 && progress < 0.96;
}

@immutable
class AudioEntry {
  const AudioEntry({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.genre,
    required this.duration,
    required this.codec,
    required this.sizeBytes,
    required this.dateAdded,
    required this.artwork,
    this.isLossless = false,
    this.isFavorite = false,
    this.isPreview = false,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String genre;
  final Duration duration;
  final String codec;
  final int sizeBytes;
  final DateTime dateAdded;
  final ArtworkTone artwork;
  final bool isLossless;
  final bool isFavorite;
  final bool isPreview;
}

@immutable
class AlbumEntry {
  const AlbumEntry({
    required this.id,
    required this.title,
    required this.artist,
    required this.trackCount,
    required this.year,
    required this.artwork,
    this.isPreview = false,
  });

  final String id;
  final String title;
  final String artist;
  final int trackCount;
  final int year;
  final ArtworkTone artwork;
  final bool isPreview;
}

@immutable
class ArtistEntry {
  const ArtistEntry({
    required this.id,
    required this.name,
    required this.albumCount,
    required this.trackCount,
    required this.accentColor,
    this.isPreview = false,
  });

  final String id;
  final String name;
  final int albumCount;
  final int trackCount;
  final Color accentColor;
  final bool isPreview;
}

@immutable
class PhotoEntry {
  const PhotoEntry({
    required this.id,
    required this.title,
    required this.albumName,
    required this.folderName,
    required this.format,
    required this.widthPx,
    required this.heightPx,
    required this.sizeBytes,
    required this.takenAt,
    required this.artwork,
    this.cameraLabel,
    this.isFavorite = false,
    this.isPreview = false,
  });

  final String id;
  final String title;
  final String albumName;
  final String folderName;
  final String format;
  final int widthPx;
  final int heightPx;
  final int sizeBytes;
  final DateTime takenAt;
  final ArtworkTone artwork;
  final String? cameraLabel;
  final bool isFavorite;
  final bool isPreview;
}

@immutable
class FolderEntry {
  const FolderEntry({
    required this.id,
    required this.name,
    required this.pathLabel,
    required this.source,
    required this.itemCount,
    required this.totalBytes,
    required this.modifiedAt,
    this.mediaType,
    this.isPreview = false,
  });

  final String id;
  final String name;
  final String pathLabel;
  final StorageSource source;
  final int itemCount;
  final int totalBytes;
  final DateTime modifiedAt;
  final MediaType? mediaType;
  final bool isPreview;
}

@immutable
class PlaylistSummary {
  const PlaylistSummary({
    required this.id,
    required this.name,
    required this.kind,
    required this.itemCount,
    required this.artwork,
    this.isPreview = false,
  });

  final String id;
  final String name;
  final String kind;
  final int itemCount;
  final ArtworkTone artwork;
  final bool isPreview;
}

@immutable
class RecentMediaItem {
  const RecentMediaItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.type,
    required this.playedAt,
    required this.artwork,
    this.duration,
    this.isPreview = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final MediaType type;
  final DateTime playedAt;
  final ArtworkTone artwork;
  final Duration? duration;
  final bool isPreview;
}

@immutable
class ConnectedServiceStatus {
  const ConnectedServiceStatus({
    required this.id,
    required this.name,
    required this.isConnected,
    required this.statusLabel,
    required this.detail,
  });

  final String id;
  final String name;
  final bool isConnected;
  final String statusLabel;
  final String detail;
}

@immutable
class LibraryCounts {
  const LibraryCounts({
    required this.videos,
    required this.audioTracks,
    required this.photos,
    required this.folders,
    required this.favorites,
    required this.playlists,
  });

  static const LibraryCounts empty = LibraryCounts(
    videos: 0,
    audioTracks: 0,
    photos: 0,
    folders: 0,
    favorites: 0,
    playlists: 0,
  );

  final int videos;
  final int audioTracks;
  final int photos;
  final int folders;
  final int favorites;
  final int playlists;
}

/// Shared UI-only playback session backing the persistent MiniPlayer.
/// NOTE: Real audio/video engine playback is NOT implemented until Phase 3.
@immutable
class PlaybackSessionState {
  const PlaybackSessionState({
    this.currentTrack,
    this.queue = const <AudioEntry>[],
    this.isPlaying = false,
    this.progress = 0.0,
    this.isPreviewSession = false,
  });

  static const PlaybackSessionState idle = PlaybackSessionState();

  final AudioEntry? currentTrack;
  final List<AudioEntry> queue;
  final bool isPlaying;
  final double progress;
  final bool isPreviewSession;

  bool get hasTrack => currentTrack != null;

  PlaybackSessionState copyWith({
    AudioEntry? currentTrack,
    bool clearTrack = false,
    List<AudioEntry>? queue,
    bool? isPlaying,
    double? progress,
    bool? isPreviewSession,
  }) {
    return PlaybackSessionState(
      currentTrack: clearTrack ? null : (currentTrack ?? this.currentTrack),
      queue: queue ?? this.queue,
      isPlaying: isPlaying ?? this.isPlaying,
      progress: progress ?? this.progress,
      isPreviewSession: isPreviewSession ?? this.isPreviewSession,
    );
  }
}

enum VideoSortField { name, dateAdded, dateModified, duration, size }

enum AudioSortField { title, artist, album, dateAdded, duration }

enum BrowseSortField { name, dateModified, size, itemCount }

@immutable
class SortConfig<T extends Enum> {
  const SortConfig({
    required this.field,
    this.ascending = true,
  });

  final T field;
  final bool ascending;

  SortConfig<T> copyWith({T? field, bool? ascending}) {
    return SortConfig<T>(
      field: field ?? this.field,
      ascending: ascending ?? this.ascending,
    );
  }
}

@immutable
class VideoFilterConfig {
  const VideoFilterConfig({
    this.fileTypes = const <String>{},
    this.resolutions = const <String>{},
    this.folders = const <String>{},
    this.favoritesOnly = false,
  });

  final Set<String> fileTypes;
  final Set<String> resolutions;
  final Set<String> folders;
  final bool favoritesOnly;

  bool get isEmpty =>
      fileTypes.isEmpty && resolutions.isEmpty && folders.isEmpty && !favoritesOnly;

  int get activeCount =>
      fileTypes.length +
      resolutions.length +
      folders.length +
      (favoritesOnly ? 1 : 0);

  VideoFilterConfig copyWith({
    Set<String>? fileTypes,
    Set<String>? resolutions,
    Set<String>? folders,
    bool? favoritesOnly,
  }) {
    return VideoFilterConfig(
      fileTypes: fileTypes ?? this.fileTypes,
      resolutions: resolutions ?? this.resolutions,
      folders: folders ?? this.folders,
      favoritesOnly: favoritesOnly ?? this.favoritesOnly,
    );
  }
}

enum SearchCategory {
  all('All'),
  videos('Videos'),
  audio('Audio'),
  photos('Photos'),
  albums('Albums'),
  artists('Artists'),
  folders('Folders'),
  playlists('Playlists');

  const SearchCategory(this.label);
  final String label;
}
