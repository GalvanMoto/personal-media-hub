import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/converters.dart';
import '../../../core/database/daos/media_library_dao.dart';
import '../../../core/di/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/widgets/action_sheets.dart';
import '../../../shared/widgets/app_bottom_navigation.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/media_card.dart';
import '../../../shared/widgets/real_thumbnail.dart';
import '../../../shared/widgets/search_field.dart';

enum _MusicTab { songs, albums, artists, genres, playlists, favorites }
enum _AudioSort { title, artist, album, dateAdded, duration }

class MusicScreen extends ConsumerStatefulWidget {
  const MusicScreen({super.key});

  @override
  ConsumerState<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends ConsumerState<MusicScreen> {
  final TextEditingController _searchController = TextEditingController();
  _MusicTab _tab = _MusicTab.songs;
  _AudioSort _sort = _AudioSort.title;
  bool _ascending = true;
  int _limit = 80;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _requestAudioAccess() async {
    final permKey = ref.read(permissionsProvider.notifier).byKey('media_audio')?.status.name ==
            'notApplicable'
        ? 'legacy_storage'
        : 'media_audio';
    await ref.read(permissionsProvider.notifier).request(permKey);
    await ref.read(mediaSyncProvider.notifier).startFullScan();
  }

  Future<void> _createPlaylistDialog() async {
    final ctrl = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Playlist'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Playlist name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (created != null && created.isNotEmpty) {
      await ref.read(mediaLibraryDaoProvider).createPlaylist(name: created, kind: 'audio');
    }
  }

  void _showTrackActions(IndexedMediaItem item) {
    final f = item.file;
    final meta = item.metadata;
    RealActionSheet.show(
      context,
      title: f.title,
      subtitle: '${meta?.artist ?? 'Unknown artist'} · ${meta?.album ?? 'Unknown album'} · ${f.mimeType}',
      actions: [
        RealActionItem(
          icon: Icons.open_in_new_rounded,
          label: 'Open with system player',
          onTap: () => unawaited(
            ref.read(systemPlatformServiceProvider).openWithSystem(
                  contentUri: f.contentUri,
                  mimeType: f.mimeType,
                ),
          ),
        ),
        RealActionItem(
          icon: item.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          label: item.isFavorite ? 'Remove from favorites' : 'Add to favorites',
          onTap: () => unawaited(ref.read(mediaLibraryDaoProvider).toggleFavorite(f.id)),
        ),
        RealActionItem(
          icon: Icons.share_outlined,
          label: 'Share via Android Sharesheet',
          onTap: () => unawaited(
            ref.read(systemPlatformServiceProvider).shareContentUris(
                  uris: [f.contentUri],
                  mimeType: f.mimeType,
                  title: f.title,
                ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final perms = ref.watch(permissionsProvider).asData?.value;
    final audioPerm = perms
        ?.where((p) => (p.key == 'media_audio' || p.key == 'legacy_storage') && p.status.name != 'notApplicable')
        .firstOrNull;
    final hasAccess = audioPerm != null && audioPerm.status.name == 'granted';

    final stream = ref.watch(mediaLibraryDaoProvider).watchMediaPage(
          mediaType: MediaType.audio,
          searchQuery: _searchController.text,
          favoritesOnly: _tab == _MusicTab.favorites,
          sortBy: _sort.name,
          ascending: _ascending,
          limit: _limit,
        );

    return Scaffold(
      body: Column(
        children: [
          AppHeader(
            title: 'Music',
            subtitle: 'Real Android MediaStore audio library',
            actions: [
              if (_tab == _MusicTab.playlists)
                IconButton(
                  tooltip: 'New playlist',
                  icon: Icon(Icons.playlist_add_rounded, color: surfaces.textPrimary),
                  onPressed: () => unawaited(_createPlaylistDialog()),
                ),
              IconButton(
                tooltip: 'Sort audio',
                icon: Icon(Icons.sort_rounded, color: surfaces.textPrimary),
                onPressed: () => SortSheet.show<_AudioSort>(
                  context,
                  title: 'Sort audio',
                  options: _AudioSort.values,
                  labelBuilder: (s) => switch (s) {
                    _AudioSort.title => 'Title',
                    _AudioSort.artist => 'Artist',
                    _AudioSort.album => 'Album',
                    _AudioSort.dateAdded => 'Date added',
                    _AudioSort.duration => 'Duration',
                  },
                  selected: _sort,
                  ascending: _ascending,
                  onApply: (field, asc) => setState(() {
                    _sort = field;
                    _ascending = asc;
                  }),
                ),
              ),
            ],
          ),
          if (!hasAccess)
            Expanded(
              child: AppEmptyState(
                icon: Icons.music_note_outlined,
                title: 'Audio Permission Required',
                description:
                    'Allow audio access to index real songs, albums, artists, and artwork from MediaStore.',
                actionLabel: audioPerm?.canRequestInApp == false
                    ? 'Open App Settings'
                    : 'Allow Audio Access',
                onAction: () => audioPerm?.canRequestInApp == false
                    ? unawaited(ref.read(systemPlatformServiceProvider).openAppSettings())
                    : unawaited(_requestAudioAccess()),
                secondaryLabel: 'All Permissions',
                onSecondaryAction: () => context.push(AppRoutes.settingsPermissions),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
              child: SearchField(
                controller: _searchController,
                hintText: 'Search songs, artists, albums…',
                onChanged: (_) => setState(() {}),
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                padding: AppSpacing.horizontalPadding,
                scrollDirection: Axis.horizontal,
                children: _MusicTab.values
                    .map(
                      (t) => Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.xs),
                        child: AppFilterChip(
                          label: switch (t) {
                            _MusicTab.songs => 'Songs',
                            _MusicTab.albums => 'Albums',
                            _MusicTab.artists => 'Artists',
                            _MusicTab.genres => 'Genres',
                            _MusicTab.playlists => 'Playlists',
                            _MusicTab.favorites => 'Favorites',
                          },
                          selected: _tab == t,
                          onSelected: () => setState(() => _tab = t),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Expanded(child: _buildBody(context, stream)),
          ],
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, Stream<List<IndexedMediaItem>> stream) {
    final surfaces = context.surfaces;
    if (_tab == _MusicTab.albums) {
      return ref.watch(albumsStreamProvider).when(
            data: (albums) {
              if (albums.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.album_outlined,
                  title: 'No Albums Yet',
                  description: 'Real albums appear once MediaStore audio tracks are indexed.',
                );
              }
              return ListView.separated(
                padding: AppSpacing.screenPadding,
                itemCount: albums.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                itemBuilder: (_, i) {
                  final a = albums[i];
                  return MediaCard(
                    padding: AppSpacing.cardPaddingCompact,
                    onTap: () {
                      _searchController.text = a.albumName;
                      setState(() => _tab = _MusicTab.songs);
                    },
                    child: Row(
                      children: [
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: RealThumbnail(
                            contentUri: a.sampleUri,
                            mediaType: 'audio',
                            borderRadius: AppSpacing.borderRadiusSm,
                            fallbackIcon: Icons.album_outlined,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.albumName, style: Theme.of(context).textTheme.titleSmall!.copyWith(color: surfaces.textPrimary)),
                              Text('${a.artistName} · ${a.trackCount} tracks', style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ),
                        Text(AppFormatters.formatBytes(a.totalBytes), style: Theme.of(context).textTheme.labelSmall),
                      ],
                    ),
                  );
                },
              );
            },
            loading: () => const LoadingSkeleton(itemCount: 4),
            error: (e, _) => AppEmptyState(icon: Icons.error_outline_rounded, title: 'Album Error', description: '$e'),
          );
    }

    if (_tab == _MusicTab.artists) {
      return ref.watch(artistsStreamProvider).when(
            data: (artists) {
              if (artists.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.person_outline_rounded,
                  title: 'No Artists Yet',
                  description: 'Real artists appear once MediaStore audio tracks are indexed.',
                );
              }
              return ListView.separated(
                padding: AppSpacing.screenPadding,
                itemCount: artists.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                itemBuilder: (_, i) {
                  final a = artists[i];
                  return MediaCard(
                    padding: AppSpacing.cardPaddingCompact,
                    onTap: () {
                      _searchController.text = a.artistName;
                      setState(() => _tab = _MusicTab.songs);
                    },
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: surfaces.accentContainer,
                          child: Text(
                            AppFormatters.initials(a.artistName),
                            style: TextStyle(color: surfaces.accent, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.artistName, style: Theme.of(context).textTheme.titleSmall!.copyWith(color: surfaces.textPrimary)),
                              Text('${a.trackCount} tracks · ${a.albumCount} albums', style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
            loading: () => const LoadingSkeleton(itemCount: 4),
            error: (e, _) => AppEmptyState(icon: Icons.error_outline_rounded, title: 'Artist Error', description: '$e'),
          );
    }

    if (_tab == _MusicTab.genres) {
      return ref.watch(genresStreamProvider).when(
            data: (genres) {
              if (genres.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.category_outlined,
                  title: 'No Genres Detected',
                  description: 'Audio files without embedded genre tags are not grouped under fictional genres.',
                );
              }
              return ListView.separated(
                padding: AppSpacing.screenPadding,
                itemCount: genres.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                itemBuilder: (_, i) => MediaCard(
                  padding: AppSpacing.cardPadding,
                  onTap: () {
                    _searchController.text = genres[i];
                    setState(() => _tab = _MusicTab.songs);
                  },
                  child: Text(genres[i], style: Theme.of(context).textTheme.titleSmall!.copyWith(color: surfaces.textPrimary)),
                ),
              );
            },
            loading: () => const LoadingSkeleton(itemCount: 4),
            error: (e, _) => AppEmptyState(icon: Icons.error_outline_rounded, title: 'Genre Error', description: '$e'),
          );
    }

    if (_tab == _MusicTab.playlists) {
      return ref.watch(playlistsStreamProvider).when(
            data: (lists) {
              if (lists.isEmpty) {
                return AppEmptyState(
                  icon: Icons.queue_music_rounded,
                  title: 'No Playlists Yet',
                  description: 'Create a real playlist persisted locally in Drift SQLite.',
                  actionLabel: 'Create Playlist',
                  onAction: () => unawaited(_createPlaylistDialog()),
                );
              }
              return ListView.separated(
                padding: AppSpacing.screenPadding,
                itemCount: lists.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                itemBuilder: (_, i) {
                  final p = lists[i];
                  return MediaCard(
                    padding: AppSpacing.cardPaddingCompact,
                    child: Row(
                      children: [
                        Icon(Icons.queue_music_rounded, color: surfaces.accent),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: Text(p.name, style: Theme.of(context).textTheme.titleSmall!.copyWith(color: surfaces.textPrimary))),
                        IconButton(
                          tooltip: 'Delete playlist',
                          icon: Icon(Icons.delete_outline_rounded, color: surfaces.error),
                          onPressed: () => unawaited(ref.read(mediaLibraryDaoProvider).deletePlaylist(p.id)),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
            loading: () => const LoadingSkeleton(itemCount: 3),
            error: (e, _) => AppEmptyState(icon: Icons.error_outline_rounded, title: 'Playlist Error', description: '$e'),
          );
    }

    return StreamBuilder<List<IndexedMediaItem>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const LoadingSkeleton(itemCount: 6);
        }
        if (snapshot.hasError) {
          return AppEmptyState(icon: Icons.error_outline_rounded, title: 'Database Error', description: '${snapshot.error}');
        }
        final items = snapshot.data ?? const <IndexedMediaItem>[];
        if (items.isEmpty) {
          return AppEmptyState(
            icon: Icons.music_note_outlined,
            title: _tab == _MusicTab.favorites ? 'No Favorite Tracks' : 'No Audio Found',
            description: _tab == _MusicTab.favorites
                ? 'Tap a song and choose Add to favorites to save it here.'
                : 'Scan your library to discover real music files from MediaStore.',
            actionLabel: _tab == _MusicTab.favorites ? null : 'Scan Library Now',
            onAction: _tab == _MusicTab.favorites
                ? null
                : () => unawaited(ref.read(mediaSyncProvider.notifier).startFullScan()),
          );
        }
        return ListView.separated(
          key: PageStorageKey<String>('audio-real-${_tab.name}'),
          padding: AppSpacing.screenPadding,
          itemCount: items.length + (items.length >= _limit ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: 2),
          itemBuilder: (_, i) {
            if (i == items.length) {
              return TextButton(
                onPressed: () => setState(() => _limit += 80),
                child: const Text('Load more'),
              );
            }
            final item = items[i];
            final f = item.file;
            final meta = item.metadata;
            return InkWell(
              borderRadius: AppSpacing.borderRadiusMd,
              onTap: () => _showTrackActions(item),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xs),
                child: Row(
                  children: [
                    SizedBox(
                      width: 46,
                      height: 46,
                      child: RealThumbnail(
                        contentUri: f.contentUri,
                        mediaType: 'audio',
                        borderRadius: AppSpacing.borderRadiusSm,
                        fallbackIcon: Icons.music_note_outlined,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                          ),
                          Text(
                            '${meta?.artist ?? 'Unknown artist'} · ${meta?.album ?? item.folderName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      f.durationMs != null
                          ? AppFormatters.formatDuration(Duration(milliseconds: f.durationMs!))
                          : '--',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (item.isFavorite) ...[
                      const SizedBox(width: 6),
                      Icon(Icons.favorite_rounded, size: 15, color: surfaces.secondary),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
