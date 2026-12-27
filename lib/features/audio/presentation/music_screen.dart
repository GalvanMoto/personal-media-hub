import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/converters.dart';
import '../../../core/database/daos/media_library_dao.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/media_actions.dart';
import '../../../shared/widgets/action_sheets.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/glass.dart';
import '../../../shared/widgets/media_feed.dart';
import '../../../shared/widgets/search_field.dart';
import '../../player/application/player_controller.dart';

enum _MusicTab { songs, albums, artists, playlists, genres, favorites }

enum _AudioSort { title, artist, album, dateAdded, duration }

/// An opened album, artist, genre or playlist. [key] is what its songs are matched by.
typedef _Collection = ({_MusicTab kind, String key, String name});

class MusicScreen extends ConsumerStatefulWidget {
  const MusicScreen({super.key});

  @override
  ConsumerState<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends ConsumerState<MusicScreen> {
  static const int _pageSize = 80;

  /// The most songs queued up by playing one from a list.
  static const int _maxQueue = 1000;

  final TextEditingController _search = TextEditingController();

  /// Picked songs: content address to library id.
  final Map<String, String> _selected = <String, String>{};
  List<IndexedMediaItem> _visible = const <IndexedMediaItem>[];
  _MusicTab _tab = _MusicTab.songs;
  _Collection? _collection;

  /// The playlist songs are being picked for, if any. Tapping a song then selects it.
  _Collection? _pickingFor;
  _AudioSort _sort = _AudioSort.title;
  bool _ascending = true;
  int _limit = _pageSize;

  bool get _inPlaylist => _collection?.kind == _MusicTab.playlists;
  bool get _showsSongs =>
      _collection != null || _tab == _MusicTab.songs || _tab == _MusicTab.favorites;

  @override
  void initState() {
    super.initState();
    _scheduleTarget();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _scheduleTarget() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = ref.read(libraryTargetProvider.notifier).take(MediaType.audio);
      if (target == null) return;
      final playlistId = target.playlistId;
      final folderId = target.folderId;
      if (playlistId != null) {
        _show(
          _MusicTab.playlists,
          collection: (kind: _MusicTab.playlists, key: playlistId, name: target.name),
        );
      } else if (folderId != null) {
        // Folders are not a Music tab of their own, so back returns to Songs.
        _show(
          _MusicTab.songs,
          collection: (kind: _MusicTab.songs, key: folderId, name: target.name),
        );
      }
    });
  }

  void _show(_MusicTab tab, {_Collection? collection, _Collection? pickingFor}) {
    setState(() {
      _tab = tab;
      _collection = collection;
      _pickingFor = pickingFor;
      _limit = _pageSize;
      _selected.clear();
      _search.clear();
    });
  }

  void _toggle(IndexedMediaItem item) => setState(() {
        if (_selected.remove(item.file.contentUri) == null) {
          _selected[item.file.contentUri] = item.file.id;
        }
      });

  void _back() {
    if (_selected.isNotEmpty) {
      setState(_selected.clear);
    } else if (_pickingFor != null) {
      _show(_MusicTab.playlists, collection: _pickingFor);
    } else if (_collection != null) {
      _show(_tab);
    }
  }

  /// Plays a song and lines up the rest of the list it was picked from.
  Future<void> _play(IndexedMediaItem item) async {
    final player = ref.read(playerProvider.notifier);
    final all =
        await ref.read(mediaLibraryDaoProvider).watchQuery(_query, limit: _maxQueue).first;
    final index = all.indexWhere((i) => i.file.id == item.file.id);
    final list = index < 0 ? [item] : all;
    await player.open(
      [
        for (final i in list)
          PlayerItem.fromFile(
            i.file,
            artist: switch (i.metadata?.artist?.trim()) {
              null || '' => null,
              final name => name,
            },
          ),
      ],
      index: index < 0 ? 0 : index,
    );
  }

  /// The list of songs on screen.
  MediaQueryArgs get _query {
    final collection = _collection;
    String? keyFor(_MusicTab kind) => collection?.kind == kind ? collection?.key : null;
    return (
      type: MediaType.audio,
      search: _search.text,
      favorites: collection == null && _tab == _MusicTab.favorites,
      folderId: keyFor(_MusicTab.songs),
      album: keyFor(_MusicTab.albums),
      artist: keyFor(_MusicTab.artists),
      genre: keyFor(_MusicTab.genres),
      playlistId: keyFor(_MusicTab.playlists),
      sortBy: _sort.name,
      ascending: _ascending,
      limit: _limit,
    );
  }

  Future<void> _delete(List<String> uris) async {
    final deleted = await deleteMedia(context, ref, uris: uris, singular: 'song', plural: 'songs');
    if (deleted && mounted) setState(_selected.clear);
  }

  Future<void> _addSelectedToPlaylist() async {
    final target = _pickingFor;
    final done = await addSongsToPlaylist(
      context,
      ref,
      _selected.values.toList(),
      playlist: target == null ? null : (id: target.key, name: target.name),
    );
    if (!done || !mounted) return;
    if (target == null) {
      setState(_selected.clear);
    } else {
      _show(_MusicTab.playlists, collection: target);
    }
  }

  Future<void> _removeFromPlaylist(IndexedMediaItem item) async {
    final playlist = _collection;
    if (playlist == null) return;
    await ref.read(mediaLibraryDaoProvider).removeFromPlaylist(playlist.key, item.file.id);
    if (mounted) showMessage(context, 'Removed from ${playlist.name}');
  }

  Future<void> _newPlaylist() async {
    final created = await createPlaylist(context, ref);
    if (created == null || !mounted) return;
    _show(
      _MusicTab.playlists,
      collection: (kind: _MusicTab.playlists, key: created.id, name: created.name),
    );
  }

  Future<void> _renamePlaylist(String id, String current) async {
    final name = await promptForName(
      context,
      title: 'Rename playlist',
      label: 'Name',
      actionLabel: 'Rename',
      initial: current,
    );
    if (name == null || name == current || !mounted) return;
    await ref.read(mediaLibraryDaoProvider).renamePlaylist(id, name);
    if (!mounted) return;
    if (_collection?.key == id) {
      setState(() => _collection = (kind: _MusicTab.playlists, key: id, name: name));
    }
    showMessage(context, 'Renamed to $name');
  }

  Future<void> _deletePlaylist(String id, String name) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete $name?',
      message: 'The songs stay on your phone. Only the playlist is removed.',
      actionLabel: 'Delete',
    );
    if (!confirmed || !mounted) return;
    if (_collection?.key == id) _show(_MusicTab.playlists);
    await ref.read(mediaLibraryDaoProvider).deletePlaylist(id);
    if (mounted) showMessage(context, 'Deleted $name');
  }

  void _showPlaylistActions(String id, String name) => unawaited(
        showActionSheet(
          context,
          title: name,
          actions: [
            SheetAction(
              icon: Icons.playlist_add_rounded,
              label: 'Add songs',
              onTap: () => _show(
                _MusicTab.songs,
                pickingFor: (kind: _MusicTab.playlists, key: id, name: name),
              ),
            ),
            SheetAction(
              icon: Icons.edit_outlined,
              label: 'Rename',
              onTap: () => unawaited(_renamePlaylist(id, name)),
            ),
            SheetAction(
              icon: Icons.delete_outline_rounded,
              label: 'Delete playlist',
              isDestructive: true,
              onTap: () => unawaited(_deletePlaylist(id, name)),
            ),
          ],
        ),
      );

  void _showSongActions(IndexedMediaItem item) {
    final f = item.file;
    final artist = item.metadata?.artist?.trim() ?? '';
    unawaited(
      showActionSheet(
        context,
        title: f.title,
        subtitle: artist.isEmpty ? MediaLibraryDao.unknownArtist : artist,
        actions: [
          SheetAction(icon: Icons.play_arrow_rounded, label: 'Play', onTap: () => unawaited(_play(item))),
          SheetAction(
            icon: Icons.playlist_add_rounded,
            label: 'Add to playlist',
            onTap: () => unawaited(addSongsToPlaylist(context, ref, [f.id])),
          ),
          if (_inPlaylist)
            SheetAction(
              icon: Icons.playlist_remove_rounded,
              label: 'Remove from this playlist',
              onTap: () => unawaited(_removeFromPlaylist(item)),
            ),
          SheetAction(
            icon: item.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            label: item.isFavorite ? 'Remove from favorites' : 'Add to favorites',
            onTap: () => unawaited(toggleFavorite(context, ref, f.id)),
          ),
          SheetAction(
            icon: Icons.share_outlined,
            label: 'Share',
            onTap: () => unawaited(
              shareMedia(context, ref, uris: [f.contentUri], mimeType: f.mimeType),
            ),
          ),
          SheetAction(
            icon: Icons.delete_outline_rounded,
            label: 'Delete',
            isDestructive: true,
            onTap: () => unawaited(_delete([f.contentUri])),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(libraryTargetProvider, (_, next) {
      if (next?.type == MediaType.audio) _scheduleTarget();
    });
    final permissions = ref.watch(permissionsProvider);
    final permission = mediaPermission(permissions.asData?.value, 'media_audio');
    final hasAccess = permission?.allowsReading ?? false;
    final collection = _collection;
    final selecting = _selected.isNotEmpty;
    final picking = _pickingFor;

    return PopScope<void>(
      canPop: !selecting && collection == null && picking == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AppPage(
        title: picking != null ? 'Add to ${picking.name}' : collection?.name ?? 'Music',
        onBack: picking != null
            ? () => _show(_MusicTab.playlists, collection: picking)
            : collection == null
                ? null
                : () => _show(_tab),
        scrollKey: PageStorageKey<String>(
          'music-${_tab.name}-${collection?.key}-${picking?.key}',
        ),
        onNearEnd: () {
          if (_showsSongs && _visible.length >= _limit) setState(() => _limit += _pageSize);
        },
        actions: [
          if (hasAccess && _inPlaylist && collection != null)
            RoundIconButton(
              icon: Icons.more_vert_rounded,
              tooltip: 'Playlist options',
              onPressed: () => _showPlaylistActions(collection.key, collection.name),
            )
          else if (hasAccess && _tab == _MusicTab.playlists)
            RoundIconButton(
              icon: Icons.add_rounded,
              tooltip: 'New playlist',
              onPressed: () => unawaited(_newPlaylist()),
            )
          else if (hasAccess && _showsSongs)
            RoundIconButton(
              icon: Icons.swap_vert_rounded,
              tooltip: 'Sort songs',
              onPressed: () => unawaited(
                SortSheet.show<_AudioSort>(
                  context,
                  title: 'Sort songs by',
                  options: _AudioSort.values,
                  labelBuilder: (s) => switch (s) {
                    _AudioSort.title => 'Title',
                    _AudioSort.artist => 'Artist',
                    _AudioSort.album => 'Album',
                    _AudioSort.dateAdded => 'Date added',
                    _AudioSort.duration => 'Length',
                  },
                  selected: _sort,
                  ascending: _ascending,
                  onApply: (field, ascending) => setState(() {
                    _sort = field;
                    _ascending = ascending;
                  }),
                ),
              ),
            ),
        ],
        floating: selecting
            ? MediaSelectionBar(
                count: _selected.length,
                onClear: () => setState(_selected.clear),
                onSelectAll: () => setState(() {
                  for (final i in _visible) {
                    _selected[i.file.contentUri] = i.file.id;
                  }
                }),
                onAddToPlaylist: () => unawaited(_addSelectedToPlaylist()),
                onShare: () => unawaited(
                  shareMedia(context, ref, uris: _selected.keys.toList(), mimeType: 'audio/*'),
                ),
                onDelete: picking != null
                    ? null
                    : () => unawaited(_delete(_selected.keys.toList())),
              )
            : null,
        slivers: (context, layout) {
          if (permissions.isLoading && permission == null) {
            return [layout.box(const LoadingSkeleton())];
          }
          if (!hasAccess) {
            return [
              AccessGate(
                permission: permission,
                icon: Icons.music_note_rounded,
                color: context.surfaces.music,
                what: 'music',
                description: 'See your songs, albums and artists, and build playlists. '
                    'Nothing is copied or uploaded.',
              ),
            ];
          }
          return [
            if (_showsSongs)
              layout.box(
                SearchField(
                  controller: _search,
                  hintText: collection == null
                      ? 'Search songs, artists, albums'
                      : 'Search in ${collection.name}',
                  onChanged: (_) => setState(() => _limit = _pageSize),
                ),
              ),
            if (collection == null && picking == null)
              SliverToBoxAdapter(
                child: ChipBar(
                  gutter: layout.gutter,
                  children: [
                    for (final tab in _MusicTab.values)
                      AppFilterChip(
                        label: switch (tab) {
                          _MusicTab.songs => 'Songs',
                          _MusicTab.albums => 'Albums',
                          _MusicTab.artists => 'Artists',
                          _MusicTab.playlists => 'Playlists',
                          _MusicTab.genres => 'Genres',
                          _MusicTab.favorites => 'Favorites',
                        },
                        selected: _tab == tab,
                        onSelected: () => _show(tab),
                      ),
                  ],
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xs)),
            if (_showsSongs)
              _songs(layout)
            else
              switch (_tab) {
                _MusicTab.albums => _albums(layout),
                _MusicTab.artists => _artists(layout),
                _MusicTab.genres => _genres(layout),
                _ => _playlists(layout),
              },
          ];
        },
      ),
    );
  }

  Widget _songs(PageLayout layout) {
    final collection = _collection;
    final searching = _search.text.trim().isNotEmpty;

    return MediaFeed(
      query: _query,
      loading: layout.box(const LoadingSkeleton()),
      empty: searching
          ? PageMessage(child: NoMatches(query: _search.text.trim()))
          : _inPlaylist
              ? PageMessage(
                  child: AppEmptyState(
                    icon: Icons.queue_music_rounded,
                    title: 'This playlist is empty',
                    description: 'Tap the songs you want, then add them all at once.',
                    actionLabel: 'Pick songs',
                    onAction: () => _show(_MusicTab.songs, pickingFor: collection),
                  ),
                )
              : _tab == _MusicTab.favorites
                  ? const PageMessage(
                      child: AppEmptyState(
                        icon: Icons.favorite_border_rounded,
                        title: 'No favorite songs yet',
                        description: 'Open the menu on a song and choose Add to favorites.',
                      ),
                    )
                  : const EmptyLibrary(icon: Icons.music_note_rounded, what: 'music'),
      builder: (context, items) {
        _visible = items;
        return AdaptiveRows(
          layout: layout,
          itemCount: items.length,
          itemBuilder: (context, i) => _songRow(items[i]),
        );
      },
    );
  }

  Widget _songRow(IndexedMediaItem item) {
    final f = item.file;
    final artist = item.metadata?.artist?.trim() ?? '';
    final selected = _selected.containsKey(f.contentUri);
    return AppRow(
      rounded: true,
      selected: selected,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 8),
      leading: SizedBox.square(
        dimension: 48,
        child: MediaThumb(
          contentUri: f.contentUri,
          type: MediaType.audio,
          borderRadius: AppSpacing.borderRadiusSm,
          selecting: _selected.isNotEmpty || _pickingFor != null,
          selected: selected,
          iconSize: 22,
        ),
      ),
      title: f.title,
      subtitle: artist.isEmpty ? MediaLibraryDao.unknownArtist : artist,
      subtitleLines: 1,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (item.isFavorite)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(Icons.favorite_rounded, size: 14, color: context.surfaces.accent),
            ),
          Text(
            AppFormatters.formatDuration(Duration(milliseconds: f.durationMs ?? 0)),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_selected.isEmpty && _pickingFor == null)
            MoreButton(onPressed: () => _showSongActions(item)),
        ],
      ),
      onTap: () =>
          _selected.isEmpty && _pickingFor == null ? unawaited(_play(item)) : _toggle(item),
      onLongPress: () => _toggle(item),
    );
  }

  Widget _albums(PageLayout layout) => ref.watch(albumsStreamProvider).when(
        loading: () => layout.box(LoadingSkeleton(gridColumns: layout.columns(150, min: 2))),
        error: (_, _) => LoadErrorSliver(onRetry: () => ref.invalidate(albumsStreamProvider)),
        data: (albums) => albums.isEmpty
            ? const EmptyLibrary(icon: Icons.album_outlined, what: 'albums')
            : CoverGrid(
                layout: layout,
                itemCount: albums.length,
                itemBuilder: (_, i) {
                  final a = albums[i];
                  return CoverTile(
                    title: a.albumName,
                    caption: a.artistName,
                    cover: MediaThumb(
                      contentUri: a.sampleUri,
                      type: MediaType.audio,
                      borderRadius: AppSpacing.borderRadiusLg,
                      iconSize: 36,
                    ),
                    onTap: () => _show(
                      _MusicTab.albums,
                      collection: (kind: _MusicTab.albums, key: a.albumName, name: a.albumName),
                    ),
                  );
                },
              ),
      );

  Widget _artists(PageLayout layout) => ref.watch(artistsStreamProvider).when(
        loading: () => layout.box(const LoadingSkeleton()),
        error: (_, _) => LoadErrorSliver(onRetry: () => ref.invalidate(artistsStreamProvider)),
        data: (artists) => artists.isEmpty
            ? const EmptyLibrary(icon: Icons.person_outline_rounded, what: 'artists')
            : AdaptiveRows(
                layout: layout,
                itemCount: artists.length,
                itemBuilder: (context, i) {
                  final a = artists[i];
                  return AppRow(
                    rounded: true,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 8),
                    leading: CircleAvatar(
                      radius: 24,
                      backgroundColor: context.surfaces.secondaryContainer,
                      child: Text(
                        AppFormatters.initials(a.artistName),
                        textScaler: TextScaler.noScaling,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall!
                            .copyWith(color: context.surfaces.music),
                      ),
                    ),
                    title: a.artistName,
                    subtitle: '${AppFormatters.count(a.trackCount, 'song')} on '
                        '${AppFormatters.count(a.albumCount, 'album')}',
                    subtitleLines: 1,
                    showChevron: true,
                    onTap: () => _show(
                      _MusicTab.artists,
                      collection: (kind: _MusicTab.artists, key: a.artistName, name: a.artistName),
                    ),
                  );
                },
              ),
      );

  Widget _genres(PageLayout layout) => ref.watch(genresStreamProvider).when(
        loading: () => layout.box(const LoadingSkeleton()),
        error: (_, _) => LoadErrorSliver(onRetry: () => ref.invalidate(genresStreamProvider)),
        data: (genres) => genres.isEmpty
            ? const PageMessage(
                child: AppEmptyState(
                  icon: Icons.category_outlined,
                  title: 'No genres found',
                  description: 'Genres appear when your song files include them.',
                ),
              )
            : AdaptiveRows(
                layout: layout,
                itemCount: genres.length,
                itemBuilder: (context, i) => AppRow(
                  rounded: true,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 8),
                  icon: Icons.graphic_eq_rounded,
                  iconColor: context.surfaces.music,
                  title: genres[i],
                  showChevron: true,
                  onTap: () => _show(
                    _MusicTab.genres,
                    collection: (kind: _MusicTab.genres, key: genres[i], name: genres[i]),
                  ),
                ),
              ),
      );

  Widget _playlists(PageLayout layout) => ref.watch(playlistsStreamProvider).when(
        loading: () => layout.box(const LoadingSkeleton(itemCount: 3)),
        error: (_, _) => LoadErrorSliver(onRetry: () => ref.invalidate(playlistsStreamProvider)),
        data: (playlists) => playlists.isEmpty
            ? PageMessage(
                child: AppEmptyState(
                  icon: Icons.queue_music_rounded,
                  title: 'No playlists yet',
                  description: 'Group songs for a mood, a drive or a workout.',
                  actionLabel: 'New playlist',
                  onAction: () => unawaited(_newPlaylist()),
                ),
              )
            : AdaptiveRows(
                layout: layout,
                itemCount: playlists.length,
                itemBuilder: (context, i) {
                  final p = playlists[i];
                  return AppRow(
                    rounded: true,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 8),
                    icon: Icons.queue_music_rounded,
                    iconColor: context.surfaces.music,
                    title: p.name,
                    subtitle: AppFormatters.count(p.trackCount, 'song'),
                    subtitleLines: 1,
                    trailing: MoreButton(onPressed: () => _showPlaylistActions(p.id, p.name)),
                    onTap: () => _show(
                      _MusicTab.playlists,
                      collection: (kind: _MusicTab.playlists, key: p.id, name: p.name),
                    ),
                  );
                },
              ),
      );
}
