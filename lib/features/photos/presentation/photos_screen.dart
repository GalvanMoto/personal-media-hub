import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/converters.dart';
import '../../../core/database/daos/media_library_dao.dart';
import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/media_actions.dart';
import '../../../shared/widgets/action_sheets.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/gallery_grid.dart';
import '../../../shared/widgets/glass.dart';
import '../../../shared/widgets/media_feed.dart';
import '../../../shared/widgets/search_field.dart';
import 'photo_viewer_screen.dart';

enum _PhotoTab { all, albums, favorites }

class PhotosScreen extends ConsumerStatefulWidget {
  const PhotosScreen({super.key});

  @override
  ConsumerState<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends ConsumerState<PhotosScreen> {
  static const int _pageSize = 400;

  final TextEditingController _search = TextEditingController();
  final GalleryZoom _zoom = GalleryZoom();
  final GalleryItems _gallery = GalleryItems();
  final Set<String> _selected = <String>{};
  List<IndexedMediaItem> _visible = const <IndexedMediaItem>[];
  _PhotoTab _tab = _PhotoTab.all;
  ({String id, String name})? _album;
  bool _searchOpen = false;
  int _limit = _pageSize;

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
      final target = ref.read(libraryTargetProvider.notifier).take(MediaType.image);
      final folderId = target?.folderId;
      if (target != null && folderId != null) {
        _show(_PhotoTab.albums, album: (id: folderId, name: target.name));
      }
    });
  }

  void _show(_PhotoTab tab, {({String id, String name})? album}) {
    setState(() {
      _tab = tab;
      _album = album;
      _limit = _pageSize;
      _selected.clear();
      _searchOpen = false;
      _search.clear();
    });
  }

  void _toggle(String uri) => setState(() {
        if (!_selected.remove(uri)) _selected.add(uri);
      });

  void _closeSearch() => setState(() {
        _searchOpen = false;
        _search.clear();
      });

  void _back() {
    if (_selected.isNotEmpty) {
      setState(_selected.clear);
    } else if (_searchOpen) {
      _closeSearch();
    } else if (_album != null) {
      _show(_PhotoTab.albums);
    }
  }

  Future<void> _delete() async {
    final deleted = await deleteMedia(
      context,
      ref,
      uris: _selected.toList(),
      singular: 'photo',
      plural: 'photos',
    );
    if (deleted && mounted) setState(_selected.clear);
  }

  void _open(IndexedMediaItem item) {
    final files = _visible.map((i) => i.file).toList(growable: false);
    unawaited(
      context.push(
        AppRoutes.photoViewer,
        extra: PhotoViewerArgs(
          items: files,
          index: files.indexOf(item.file),
          heroPrefix: 'photos',
          all: files.length < _limit ? null : _allPhotos(),
        ),
      ),
    );
  }

  MediaQueryArgs get _query => (
        type: MediaType.image,
        search: _search.text,
        favorites: _tab == _PhotoTab.favorites,
        folderId: _album?.id,
        album: null,
        artist: null,
        genre: null,
        playlistId: null,
        sortBy: 'dateModified',
        ascending: false,
        limit: _limit,
      );

  Future<List<MediaFileRow>> _allPhotos() async {
    final items = await ref.read(mediaLibraryDaoProvider).watchQuery(_query, limit: 1 << 30).first;
    return items.map((i) => i.file).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(libraryTargetProvider, (_, next) {
      if (next?.type == MediaType.image) _scheduleTarget();
    });
    final permissions = ref.watch(permissionsProvider);
    final permission = mediaPermission(permissions.asData?.value, 'media_images');
    final hasAccess = permission?.allowsReading ?? false;
    final album = _album;
    final selecting = _selected.isNotEmpty;
    final showsAlbums = _tab == _PhotoTab.albums && album == null;

    return PopScope<void>(
      canPop: !selecting && !_searchOpen && album == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: GalleryPinch(
        zoom: _zoom,
        child: AppPage(
          title: album?.name ?? 'Photos',
          onBack: album == null ? null : () => _show(_PhotoTab.albums),
          scrollKey: PageStorageKey<String>('photos-${_tab.name}-${album?.id}'),
          onNearEnd: () {
            if (!showsAlbums && _visible.length >= _limit) setState(() => _limit += _pageSize);
          },
          actions: [
            if (hasAccess && !showsAlbums)
              RoundIconButton(
                icon: _searchOpen ? Icons.close_rounded : Icons.search_rounded,
                tooltip: _searchOpen ? 'Close search' : 'Search photos',
                onPressed: _searchOpen ? _closeSearch : () => setState(() => _searchOpen = true),
              ),
          ],
          floating: selecting
              ? MediaSelectionBar(
                  count: _selected.length,
                  onClear: () => setState(_selected.clear),
                  onSelectAll: () => setState(
                    () => _selected.addAll(_visible.map((i) => i.file.contentUri)),
                  ),
                  onShare: () => unawaited(
                    shareMedia(context, ref, uris: _selected.toList(), mimeType: 'image/*'),
                  ),
                  onDelete: () => unawaited(_delete()),
                )
              : null,
          slivers: (context, layout) {
            if (permissions.isLoading && permission == null) {
              return [layout.box(LoadingSkeleton(gridColumns: layout.columns(96, min: 3)))];
            }
            if (!hasAccess) {
              return [
                AccessGate(
                  permission: permission,
                  icon: Icons.photo_library_outlined,
                  color: context.surfaces.photo,
                  what: 'photos',
                  description: 'Share all your photos, or only the ones you pick. '
                      'Nothing is copied or uploaded.',
                ),
              ];
            }
            return [
              if (permission?.status == PermissionStatusDto.limitedAccess)
                layout.box(
                  NoticeRow(
                    text: 'Only the photos you picked are shown',
                    actionLabel: 'Pick more',
                    onAction: () => unawaited(requestAccess(ref, permission)),
                  ),
                  bottom: AppSpacing.sm,
                ),
              if (_searchOpen)
                layout.box(
                  SearchField(
                    controller: _search,
                    hintText: 'Search by file name',
                    autofocus: true,
                    onChanged: (_) => setState(() => _limit = _pageSize),
                  ),
                ),
              if (album == null)
                SliverToBoxAdapter(
                  child: ChipBar(
                    gutter: layout.gutter,
                    children: [
                      for (final tab in _PhotoTab.values)
                        AppFilterChip(
                          label: switch (tab) {
                            _PhotoTab.all => 'All',
                            _PhotoTab.albums => 'Albums',
                            _PhotoTab.favorites => 'Favorites',
                          },
                          selected: _tab == tab,
                          onSelected: () => _show(tab),
                        ),
                    ],
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxs)),
              if (showsAlbums) _albums(layout) else _photos(layout),
            ];
          },
        ),
      ),
    );
  }

  Widget _albums(PageLayout layout) {
    return ref.watch(foldersByTypeProvider(MediaType.image)).when(
          loading: () => layout.box(LoadingSkeleton(gridColumns: layout.columns(150, min: 2))),
          error: (_, _) => LoadErrorSliver(
            onRetry: () => ref.invalidate(foldersByTypeProvider(MediaType.image)),
          ),
          data: (folders) => folders.isEmpty
              ? const EmptyLibrary(icon: Icons.photo_album_outlined, what: 'albums')
              : CoverGrid(
                  layout: layout,
                  itemCount: folders.length,
                  itemBuilder: (_, i) {
                    final f = folders[i];
                    return FolderTile(
                      folderId: f.id,
                      name: f.displayName,
                      caption: AppFormatters.count(f.itemCount, 'item'),
                      type: MediaType.image,
                      onTap: () => _show(_PhotoTab.albums, album: (id: f.id, name: f.displayName)),
                    );
                  },
                ),
        );
  }

  Widget _photos(PageLayout layout) {
    final searching = _search.text.trim().isNotEmpty;
    final level = ref.watch(
      appPreferencesProvider.select((p) => p.asData?.value.photoGridLevel ?? 2),
    );
    return MediaFeed(
      query: _query,
      loading: GallerySkeleton(width: layout.width, level: level),
      empty: searching
          ? PageMessage(child: NoMatches(query: _search.text.trim()))
          : _tab == _PhotoTab.favorites
              ? const PageMessage(
                  child: AppEmptyState(
                    icon: Icons.favorite_border_rounded,
                    title: 'No favorite photos yet',
                    description: 'Open a photo and tap the heart.',
                  ),
                )
              : const EmptyLibrary(icon: Icons.image_outlined, what: 'photos'),
      builder: (context, items) {
        _visible = items;
        _gallery.show(items, dated: true);
        return GallerySliver(
          sections: _gallery.sections,
          aspects: _gallery.aspects,
          width: layout.width,
          gutter: layout.gutter,
          level: level,
          zoom: _zoom,
          onLevel: (level) => unawaited(
            ref.read(appPreferencesProvider.notifier).setPhotoGridLevel(level),
          ),
          itemBuilder: (_, i, size) => _photo(items[i], size),
        );
      },
    );
  }

  Widget _photo(IndexedMediaItem item, Size size) {
    final uri = item.file.contentUri;
    final selected = _selected.contains(uri);
    return Semantics(
      button: true,
      selected: selected,
      label: item.file.displayName,
      child: GestureDetector(
        onTap: () => _selected.isEmpty ? _open(item) : _toggle(uri),
        onLongPress: () => _toggle(uri),
        child: Hero(
          tag: 'photos-${item.file.id}',
          child: MediaThumb(
            contentUri: uri,
            type: MediaType.image,
            size: size.width,
            height: size.height,
            isFavorite: item.isFavorite,
            selecting: _selected.isNotEmpty,
            selected: selected,
          ),
        ),
      ),
    );
  }
}
