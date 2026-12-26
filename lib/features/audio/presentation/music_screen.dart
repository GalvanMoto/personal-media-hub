import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/media_models.dart';
import '../../../shared/widgets/app_bottom_navigation.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/media_card.dart';
import '../../../shared/widgets/media_hub_logo.dart';
import '../../../shared/widgets/music_cards.dart';
import '../../../shared/widgets/search_field.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/sort_bottom_sheet.dart';
import 'queue_sheet.dart';

enum _MusicSection { overview, songs, albums, artists, genres, playlists, favorites }

class MusicScreen extends ConsumerStatefulWidget {
  const MusicScreen({super.key});

  @override
  ConsumerState<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends ConsumerState<MusicScreen> {
  final TextEditingController _searchController = TextEditingController();
  _MusicSection _section = _MusicSection.overview;
  bool _losslessOnly = false;
  SortConfig<AudioSortField> _sort = const SortConfig(field: AudioSortField.title);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AudioEntry> _filterAndSort(List<AudioEntry> tracks) {
    final q = _searchController.text.trim().toLowerCase();
    final filtered = tracks.where((t) {
      if (_section == _MusicSection.favorites && !t.isFavorite) return false;
      if (_losslessOnly && !t.isLossless) return false;
      if (q.isNotEmpty) {
        final match = t.title.toLowerCase().contains(q) ||
            t.artist.toLowerCase().contains(q) ||
            t.album.toLowerCase().contains(q) ||
            t.genre.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      final cmp = switch (_sort.field) {
        AudioSortField.title => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        AudioSortField.artist => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
        AudioSortField.album => a.album.toLowerCase().compareTo(b.album.toLowerCase()),
        AudioSortField.dateAdded => a.dateAdded.compareTo(b.dateAdded),
        AudioSortField.duration => a.duration.compareTo(b.duration),
      };
      return _sort.ascending ? cmp : -cmp;
    });
    return filtered;
  }

  void _selectPreviewTrack(AudioEntry track, List<AudioEntry> queue) {
    ref.read(playbackSessionProvider.notifier).selectTrack(track, queue: queue);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 80),
          content: Text(
            'Loaded "${track.title}" into Mini-Player (UI preview only — Media3 engine in Phase 3).',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final animationsEnabled = ref.watch(animationsEnabledProvider);
    final previewEnabled = ref.watch(previewDataEnabledProvider);
    final session = ref.watch(playbackSessionProvider);

    final tracksAsync = ref.watch(audioTracksProvider);
    final albumsAsync = ref.watch(audioAlbumsProvider);
    final artistsAsync = ref.watch(audioArtistsProvider);
    final genresAsync = ref.watch(audioGenresProvider);
    final playlistsAsync = ref.watch(playlistsProvider);

    return Scaffold(
      body: Column(
        children: [
          AppHeader(
            title: 'Music',
            subtitle: previewEnabled ? 'Showing isolated UI preview data' : 'Lossless-ready audio hub',
            actions: [
              IconButton(
                tooltip: 'Open queue',
                icon: Badge(
                  isLabelVisible: session.queue.isNotEmpty,
                  label: Text('${session.queue.length}'),
                  child: Icon(Icons.queue_music_rounded, color: surfaces.textPrimary),
                ),
                onPressed: () => unawaited(QueueBottomSheet.show(context)),
              ),
              IconButton(
                tooltip: 'Sort tracks',
                icon: Icon(Icons.sort_rounded, color: surfaces.textPrimary),
                onPressed: () => SortBottomSheet.show<AudioSortField>(
                  context,
                  title: 'Sort tracks',
                  options: AudioSortField.values,
                  labelBuilder: (f) => switch (f) {
                    AudioSortField.title => 'Title',
                    AudioSortField.artist => 'Artist',
                    AudioSortField.album => 'Album',
                    AudioSortField.dateAdded => 'Date added',
                    AudioSortField.duration => 'Duration',
                  },
                  current: _sort,
                  onApply: (updated) => setState(() => _sort = updated),
                ),
              ),
            ],
          ),
          if (previewEnabled)
            PreviewModeBanner(
              onDisable: () => unawaited(
                ref.read(appPreferencesProvider.notifier).setPreviewDataEnabled(false),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
            child: SearchField(
              controller: _searchController,
              hintText: 'Search songs, albums, artists…',
              onChanged: (_) => setState(() {}),
              trailing: IconButton(
                tooltip: 'Filter lossless only',
                icon: Icon(
                  Icons.high_quality_outlined,
                  size: 20,
                  color: _losslessOnly ? surfaces.secondary : surfaces.textSecondary,
                ),
                onPressed: () => setState(() => _losslessOnly = !_losslessOnly),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              scrollDirection: Axis.horizontal,
              children: [
                AppFilterChip(
                  label: 'Overview',
                  selected: _section == _MusicSection.overview,
                  onSelected: () => setState(() => _section = _MusicSection.overview),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppFilterChip(
                  label: 'Songs',
                  selected: _section == _MusicSection.songs,
                  onSelected: () => setState(() => _section = _MusicSection.songs),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppFilterChip(
                  label: 'Albums',
                  selected: _section == _MusicSection.albums,
                  onSelected: () => setState(() => _section = _MusicSection.albums),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppFilterChip(
                  label: 'Artists',
                  selected: _section == _MusicSection.artists,
                  onSelected: () => setState(() => _section = _MusicSection.artists),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppFilterChip(
                  label: 'Genres',
                  selected: _section == _MusicSection.genres,
                  onSelected: () => setState(() => _section = _MusicSection.genres),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppFilterChip(
                  label: 'Playlists',
                  selected: _section == _MusicSection.playlists,
                  onSelected: () => setState(() => _section = _MusicSection.playlists),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppFilterChip(
                  label: 'Favorites',
                  icon: Icons.favorite_outline_rounded,
                  selected: _section == _MusicSection.favorites,
                  onSelected: () => setState(() => _section = _MusicSection.favorites),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Expanded(
            child: tracksAsync.when(
              data: (allTracks) {
                if (allTracks.isEmpty) {
                  return AppEmptyState(
                    icon: Icons.music_note_outlined,
                    title: 'No Music Indexed Yet',
                    description:
                        'FLAC/MP3/AAC indexing and background MediaLibraryService playback '
                        'start in Phase 3.',
                    actionLabel: previewEnabled ? null : 'Preview UI Layout',
                    onAction: previewEnabled
                        ? null
                        : () => unawaited(
                              ref
                                  .read(appPreferencesProvider.notifier)
                                  .setPreviewDataEnabled(true),
                            ),
                  );
                }

                final filteredTracks = _filterAndSort(allTracks);
                final albums = albumsAsync.asData?.value ?? const <AlbumEntry>[];
                final artists = artistsAsync.asData?.value ?? const <ArtistEntry>[];
                final genres = genresAsync.asData?.value ?? const <String>[];
                final playlists = playlistsAsync.asData?.value ?? const <PlaylistSummary>[];

                if (_section == _MusicSection.songs || _section == _MusicSection.favorites) {
                  if (filteredTracks.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No Matching Tracks',
                      description: 'Adjust search text or lossless filter.',
                    );
                  }
                  return ListView.builder(
                    key: PageStorageKey<String>('music-${_section.name}'),
                    padding: AppSpacing.screenPadding,
                    itemCount: filteredTracks.length,
                    itemBuilder: (_, i) {
                      final t = filteredTracks[i];
                      final isCurrent = session.currentTrack?.id == t.id;
                      return SongTile(
                        track: t,
                        isCurrent: isCurrent,
                        isPlaying: isCurrent && session.isPlaying,
                        onTap: () => _selectPreviewTrack(t, filteredTracks),
                      );
                    },
                  );
                }

                if (_section == _MusicSection.albums) {
                  return LayoutBuilder(
                    builder: (_, constraints) {
                      final cols = constraints.maxWidth >= 600 ? 4 : 2;
                      return GridView.builder(
                        key: const PageStorageKey<String>('music-albums'),
                        padding: AppSpacing.screenPadding,
                        itemCount: albums.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: AppSpacing.sm,
                          crossAxisSpacing: AppSpacing.sm,
                          childAspectRatio: 0.78,
                        ),
                        itemBuilder: (_, i) => AlbumCard(
                          album: albums[i],
                          width: double.infinity,
                          animationsEnabled: animationsEnabled,
                          onTap: () => setState(() => _section = _MusicSection.songs),
                        ),
                      );
                    },
                  );
                }

                if (_section == _MusicSection.artists) {
                  return GridView.builder(
                    key: const PageStorageKey<String>('music-artists'),
                    padding: AppSpacing.screenPadding,
                    itemCount: artists.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: AppSpacing.sm,
                      crossAxisSpacing: AppSpacing.sm,
                      childAspectRatio: 0.85,
                    ),
                    itemBuilder: (_, i) => ArtistCard(
                      artist: artists[i],
                      width: double.infinity,
                      animationsEnabled: animationsEnabled,
                      onTap: () => setState(() => _section = _MusicSection.songs),
                    ),
                  );
                }

                if (_section == _MusicSection.genres) {
                  return ListView.separated(
                    key: const PageStorageKey<String>('music-genres'),
                    padding: AppSpacing.screenPadding,
                    itemCount: genres.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (_, i) => MediaCard(
                      padding: AppSpacing.cardPadding,
                      onTap: () {
                        _searchController.text = genres[i];
                        setState(() => _section = _MusicSection.songs);
                      },
                      child: Row(
                        children: [
                          Icon(Icons.album_outlined, color: surfaces.secondary),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(child: Text(genres[i], style: Theme.of(context).textTheme.titleMedium)),
                          Icon(Icons.chevron_right_rounded, color: surfaces.textTertiary),
                        ],
                      ),
                    ),
                  );
                }

                if (_section == _MusicSection.playlists) {
                  return ListView.separated(
                    key: const PageStorageKey<String>('music-playlists'),
                    padding: AppSpacing.screenPadding,
                    itemCount: playlists.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (_, i) {
                      final p = playlists[i];
                      return MediaCard(
                        padding: AppSpacing.cardPaddingCompact,
                        onTap: () => setState(() => _section = _MusicSection.songs),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 48,
                              height: 48,
                              child: ArtworkSurface(
                                tone: p.artwork,
                                borderRadius: AppSpacing.borderRadiusSm,
                                iconSize: 20,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.name, style: Theme.of(context).textTheme.titleMedium),
                                  Text(
                                    '${p.kind} · ${p.itemCount} items',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, color: surfaces.textTertiary),
                          ],
                        ),
                      );
                    },
                  );
                }

                // Overview
                return ListView(
                  key: const PageStorageKey<String>('music-overview'),
                  padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                  children: [
                    SectionHeader(
                      title: 'Recently Played',
                      actionLabel: 'Songs',
                      onAction: () => setState(() => _section = _MusicSection.songs),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.xs,
                        AppSpacing.md,
                        AppSpacing.xs,
                      ),
                    ),
                    Padding(
                      padding: AppSpacing.horizontalPadding,
                      child: MediaCard(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        child: Column(
                          children: filteredTracks.take(3).map((t) {
                            final isCurrent = session.currentTrack?.id == t.id;
                            return SongTile(
                              track: t,
                              isCurrent: isCurrent,
                              isPlaying: isCurrent && session.isPlaying,
                              onTap: () => _selectPreviewTrack(t, filteredTracks),
                            );
                          }).toList(growable: false),
                        ),
                      ),
                    ),
                    if (albums.isNotEmpty) ...[
                      SectionHeader(
                        title: 'Albums',
                        actionLabel: 'See all',
                        onAction: () => setState(() => _section = _MusicSection.albums),
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.lg,
                          AppSpacing.md,
                          AppSpacing.xs,
                        ),
                      ),
                      SizedBox(
                        height: 214,
                        child: ListView.separated(
                          padding: AppSpacing.horizontalPadding,
                          scrollDirection: Axis.horizontal,
                          itemCount: albums.length,
                          separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
                          itemBuilder: (_, i) => AlbumCard(
                            album: albums[i],
                            animationsEnabled: animationsEnabled,
                            onTap: () => setState(() => _section = _MusicSection.songs),
                          ),
                        ),
                      ),
                    ],
                    if (artists.isNotEmpty) ...[
                      SectionHeader(
                        title: 'Artists',
                        actionLabel: 'See all',
                        onAction: () => setState(() => _section = _MusicSection.artists),
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.lg,
                          AppSpacing.md,
                          AppSpacing.xs,
                        ),
                      ),
                      SizedBox(
                        height: 142,
                        child: ListView.separated(
                          padding: AppSpacing.horizontalPadding,
                          scrollDirection: Axis.horizontal,
                          itemCount: artists.length,
                          separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
                          itemBuilder: (_, i) => ArtistCard(
                            artist: artists[i],
                            animationsEnabled: animationsEnabled,
                            onTap: () => setState(() => _section = _MusicSection.songs),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.only(top: AppSpacing.sm),
                child: LoadingSkeleton(itemCount: 5),
              ),
              error: (err, _) => AppEmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Unable to Load Music',
                description: '$err',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
