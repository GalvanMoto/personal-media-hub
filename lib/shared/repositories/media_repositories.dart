import '../models/media_models.dart';

/// Phase 2 repository contracts designed for clean replacement by Drift + Kotlin
/// implementations in Phases 3–6. Production defaults return honest empty results.
abstract interface class MediaRepository {
  Future<LibraryCounts> getCounts();
  Future<List<RecentMediaItem>> getRecentlyPlayed();
  Future<List<FolderEntry>> getFolders();
}

abstract interface class VideoRepository {
  Future<List<VideoEntry>> getVideos();
  Future<List<VideoEntry>> getContinueWatching();
  Future<List<VideoEntry>> getRecentlyAdded();
  Future<List<VideoEntry>> getFavorites();
  Future<List<FolderEntry>> getVideoFolders();
}

abstract interface class AudioRepository {
  Future<List<AudioEntry>> getTracks();
  Future<List<AudioEntry>> getRecentlyPlayed();
  Future<List<AlbumEntry>> getAlbums();
  Future<List<ArtistEntry>> getArtists();
  Future<List<String>> getGenres();
  Future<List<AudioEntry>> getFavorites();
}

abstract interface class PhotoRepository {
  Future<List<PhotoEntry>> getPhotos();
  Future<List<FolderEntry>> getAlbums();
  Future<List<PhotoEntry>> getFavorites();
}

abstract interface class PlaylistRepository {
  Future<List<PlaylistSummary>> getPlaylists();
}

abstract interface class PlaybackRepository {
  Future<PlaybackSessionState> loadLastSession();
}

abstract interface class CloudAccountRepository {
  Future<List<ConnectedServiceStatus>> getServiceStatuses();
}

// ---------------------------------------------------------------------------
// Honest production Phase 2 implementations (zero fake media, zero fake auth).
// Replaced incrementally by Drift-backed & Kotlin-backed implementations in P3–P6.
// ---------------------------------------------------------------------------

class EmptyMediaRepository implements MediaRepository {
  const EmptyMediaRepository();

  @override
  Future<LibraryCounts> getCounts() async => LibraryCounts.empty;

  @override
  Future<List<RecentMediaItem>> getRecentlyPlayed() async => const <RecentMediaItem>[];

  @override
  Future<List<FolderEntry>> getFolders() async => const <FolderEntry>[];
}

class EmptyVideoRepository implements VideoRepository {
  const EmptyVideoRepository();

  @override
  Future<List<VideoEntry>> getVideos() async => const <VideoEntry>[];

  @override
  Future<List<VideoEntry>> getContinueWatching() async => const <VideoEntry>[];

  @override
  Future<List<VideoEntry>> getRecentlyAdded() async => const <VideoEntry>[];

  @override
  Future<List<VideoEntry>> getFavorites() async => const <VideoEntry>[];

  @override
  Future<List<FolderEntry>> getVideoFolders() async => const <FolderEntry>[];
}

class EmptyAudioRepository implements AudioRepository {
  const EmptyAudioRepository();

  @override
  Future<List<AudioEntry>> getTracks() async => const <AudioEntry>[];

  @override
  Future<List<AudioEntry>> getRecentlyPlayed() async => const <AudioEntry>[];

  @override
  Future<List<AlbumEntry>> getAlbums() async => const <AlbumEntry>[];

  @override
  Future<List<ArtistEntry>> getArtists() async => const <ArtistEntry>[];

  @override
  Future<List<String>> getGenres() async => const <String>[];

  @override
  Future<List<AudioEntry>> getFavorites() async => const <AudioEntry>[];
}

class EmptyPhotoRepository implements PhotoRepository {
  const EmptyPhotoRepository();

  @override
  Future<List<PhotoEntry>> getPhotos() async => const <PhotoEntry>[];

  @override
  Future<List<FolderEntry>> getAlbums() async => const <FolderEntry>[];

  @override
  Future<List<PhotoEntry>> getFavorites() async => const <PhotoEntry>[];
}

class EmptyPlaylistRepository implements PlaylistRepository {
  const EmptyPlaylistRepository();

  @override
  Future<List<PlaylistSummary>> getPlaylists() async => const <PlaylistSummary>[];
}

class EmptyPlaybackRepository implements PlaybackRepository {
  const EmptyPlaybackRepository();

  @override
  Future<PlaybackSessionState> loadLastSession() async => PlaybackSessionState.idle;
}

/// Always reports real unlinked status — never fabricates Google/YouTube/Cast connections.
class DisconnectedCloudAccountRepository implements CloudAccountRepository {
  const DisconnectedCloudAccountRepository();

  @override
  Future<List<ConnectedServiceStatus>> getServiceStatuses() async => const <ConnectedServiceStatus>[
        ConnectedServiceStatus(
          id: 'google_drive',
          name: 'Google Drive',
          isConnected: false,
          statusLabel: 'Not connected',
          detail: 'OAuth 2.0 integration scheduled for Phase 5 (drive.file scope).',
        ),
        ConnectedServiceStatus(
          id: 'youtube',
          name: 'YouTube',
          isConnected: false,
          statusLabel: 'Not connected',
          detail: 'Private-by-default resumable uploads scheduled for Phase 5.',
        ),
        ConnectedServiceStatus(
          id: 'casting',
          name: 'Casting & DLNA',
          isConnected: false,
          statusLabel: 'No device',
          detail: 'Google Cast & DLNA/UPnP discovery scheduled for Phase 6.',
        ),
      ];
}
