import '../../shared/models/media_models.dart';
import '../../shared/repositories/media_repositories.dart';
import '../database/converters.dart';
import 'preview_fixtures.dart';

/// Development-only mock repositories backing UI layout previews.
/// Strictly separated from production Drift-backed repositories.
class PreviewMediaRepository implements MediaRepository {
  const PreviewMediaRepository();

  @override
  Future<LibraryCounts> getCounts() async => LibraryCounts(
        videos: PreviewFixtures.videos.length,
        audioTracks: PreviewFixtures.tracks.length,
        photos: PreviewFixtures.photos.length,
        folders: PreviewFixtures.folders.length,
        favorites: PreviewFixtures.videos.where((v) => v.isFavorite).length +
            PreviewFixtures.tracks.where((t) => t.isFavorite).length +
            PreviewFixtures.photos.where((p) => p.isFavorite).length,
        playlists: PreviewFixtures.playlists.length,
      );

  @override
  Future<List<RecentMediaItem>> getRecentlyPlayed() async => PreviewFixtures.recentMedia;

  @override
  Future<List<FolderEntry>> getFolders() async => PreviewFixtures.folders;
}

class PreviewVideoRepository implements VideoRepository {
  const PreviewVideoRepository();

  @override
  Future<List<VideoEntry>> getVideos() async => PreviewFixtures.videos;

  @override
  Future<List<VideoEntry>> getContinueWatching() async =>
      PreviewFixtures.videos.where((v) => v.hasResumeProgress).toList(growable: false);

  @override
  Future<List<VideoEntry>> getRecentlyAdded() async => PreviewFixtures.videos;

  @override
  Future<List<VideoEntry>> getFavorites() async =>
      PreviewFixtures.videos.where((v) => v.isFavorite).toList(growable: false);

  @override
  Future<List<FolderEntry>> getVideoFolders() async => PreviewFixtures.folders
      .where((f) => f.mediaType == MediaType.video)
      .toList(growable: false);
}

class PreviewAudioRepository implements AudioRepository {
  const PreviewAudioRepository();

  @override
  Future<List<AudioEntry>> getTracks() async => PreviewFixtures.tracks;

  @override
  Future<List<AudioEntry>> getRecentlyPlayed() async =>
      PreviewFixtures.tracks.take(3).toList(growable: false);

  @override
  Future<List<AlbumEntry>> getAlbums() async => PreviewFixtures.albums;

  @override
  Future<List<ArtistEntry>> getArtists() async => PreviewFixtures.artists;

  @override
  Future<List<String>> getGenres() async => PreviewFixtures.tracks
      .map((t) => t.genre)
      .toSet()
      .toList(growable: false)
    ..sort();

  @override
  Future<List<AudioEntry>> getFavorites() async =>
      PreviewFixtures.tracks.where((t) => t.isFavorite).toList(growable: false);
}

class PreviewPhotoRepository implements PhotoRepository {
  const PreviewPhotoRepository();

  @override
  Future<List<PhotoEntry>> getPhotos() async => PreviewFixtures.photos;

  @override
  Future<List<FolderEntry>> getAlbums() async {
    final grouped = <String, List<PhotoEntry>>{};
    for (final p in PreviewFixtures.photos) {
      grouped.putIfAbsent(p.albumName, () => <PhotoEntry>[]).add(p);
    }
    return grouped.entries
        .map(
          (entry) => FolderEntry(
            id: 'preview-photo-album-${entry.key}',
            name: entry.key,
            pathLabel: entry.value.first.folderName,
            source: StorageSource.mediastore,
            itemCount: entry.value.length,
            totalBytes: entry.value.fold(0, (sum, p) => sum + p.sizeBytes),
            modifiedAt: entry.value.first.takenAt,
            mediaType: MediaType.image,
            isPreview: true,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<List<PhotoEntry>> getFavorites() async =>
      PreviewFixtures.photos.where((p) => p.isFavorite).toList(growable: false);
}

class PreviewPlaylistRepository implements PlaylistRepository {
  const PreviewPlaylistRepository();

  @override
  Future<List<PlaylistSummary>> getPlaylists() async => PreviewFixtures.playlists;
}
