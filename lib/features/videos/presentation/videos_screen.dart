import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/converters.dart';
import '../../../core/database/daos/media_library_dao.dart';
import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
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

enum _VideoTab { all, folders, favorites }

enum _VideoSort { dateModified, dateAdded, name, duration, size }

class VideosScreen extends ConsumerStatefulWidget {
  const VideosScreen({super.key});

  @override
  ConsumerState<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends ConsumerState<VideosScreen> {
  static const int _pageSize = 60;

  final TextEditingController _search = TextEditingController();
  final Set<String> _selected = <String>{};
  List<IndexedMediaItem> _visible = const <IndexedMediaItem>[];
  _VideoTab _tab = _VideoTab.all;
  _VideoSort _sort = _VideoSort.dateModified;
  ({String id, String name})? _folder;
  bool _ascending = false;
  bool _listView = false;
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

  /// Opens the folder another screen asked for, once this tab is on screen.
  void _scheduleTarget() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = ref.read(libraryTargetProvider.notifier).take(MediaType.video);
      final folderId = target?.folderId;
      if (target != null && folderId != null) {
        _search.clear();
        _show(_VideoTab.folders, folder: (id: folderId, name: target.name));
      }
    });
  }

  void _show(_VideoTab tab, {({String id, String name})? folder}) {
    setState(() {
      _tab = tab;
      _folder = folder;
      _limit = _pageSize;
      _selected.clear();
    });
  }

  void _toggle(String uri) => setState(() {
        if (!_selected.remove(uri)) _selected.add(uri);
      });

  void _back() {
    if (_selected.isNotEmpty) {
      setState(_selected.clear);
    } else if (_folder != null) {
      _show(_VideoTab.folders);
    }
  }

  Future<void> _delete(List<String> uris) async {
    final deleted =
        await deleteMedia(context, ref, uris: uris, singular: 'video', plural: 'videos');
    if (deleted && mounted) setState(_selected.clear);
  }

  void _open(IndexedMediaItem item) => unawaited(
        openMedia(
          context,
          ref,
          contentUri: item.file.contentUri,
          mimeType: item.file.mimeType,
        ),
      );

  void _showActions(IndexedMediaItem item) {
    final f = item.file;
    unawaited(
      showActionSheet(
        context,
        title: f.title,
        subtitle: '${AppFormatters.formatBytes(f.sizeBytes)} in ${item.folderName}',
        actions: [
          SheetAction(icon: Icons.play_arrow_rounded, label: 'Play', onTap: () => _open(item)),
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
      if (next?.type == MediaType.video) _scheduleTarget();
    });
    final surfaces = context.surfaces;
    final permissions = ref.watch(permissionsProvider);
    final permission = mediaPermission(permissions.asData?.value, 'media_video');
    final hasAccess = permission?.allowsReading ?? false;
    final folder = _folder;
    final selecting = _selected.isNotEmpty;

    return PopScope<void>(
      canPop: !selecting && folder == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AppPage(
        title: folder?.name ?? 'Videos',
        onBack: folder == null ? null : () => _show(_VideoTab.folders),
        scrollKey: PageStorageKey<String>('videos-${_tab.name}-${folder?.id}'),
        onNearEnd: () {
          if (_visible.length >= _limit) setState(() => _limit += _pageSize);
        },
        actions: [
          if (hasAccess && (_tab != _VideoTab.folders || folder != null)) ...[
            RoundIconButton(
              icon: _listView ? Icons.grid_view_rounded : Icons.view_agenda_outlined,
              tooltip: _listView ? 'Show as grid' : 'Show as list',
              onPressed: () => setState(() => _listView = !_listView),
            ),
            RoundIconButton(
              icon: Icons.swap_vert_rounded,
              tooltip: 'Sort videos',
              onPressed: () => unawaited(
                SortSheet.show<_VideoSort>(
                  context,
                  title: 'Sort videos by',
                  options: _VideoSort.values,
                  labelBuilder: (s) => switch (s) {
                    _VideoSort.dateModified => 'Last changed',
                    _VideoSort.dateAdded => 'Date added',
                    _VideoSort.name => 'Name',
                    _VideoSort.duration => 'Length',
                    _VideoSort.size => 'Size',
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
        ],
        floating: selecting
            ? MediaSelectionBar(
                count: _selected.length,
                onClear: () => setState(_selected.clear),
                onSelectAll: () => setState(
                  () => _selected.addAll(_visible.map((i) => i.file.contentUri)),
                ),
                onShare: () => unawaited(
                  shareMedia(context, ref, uris: _selected.toList(), mimeType: 'video/*'),
                ),
                onDelete: () => unawaited(_delete(_selected.toList())),
              )
            : null,
        slivers: (context, layout) {
          if (permissions.isLoading && permission == null) {
            return [layout.box(LoadingSkeleton(gridColumns: layout.columns(170, min: 2)))];
          }
          if (!hasAccess) {
            return [
              AccessGate(
                permission: permission,
                icon: Icons.play_circle_outline_rounded,
                color: surfaces.video,
                what: 'videos',
                description: 'See every video on this phone in one place. '
                    'Nothing is copied or uploaded.',
              ),
            ];
          }
          final showsFolders = _tab == _VideoTab.folders && folder == null;
          return [
            if (permission?.status == PermissionStatusDto.limitedAccess)
              layout.box(
                NoticeRow(
                  text: 'Only the videos you picked are shown',
                  actionLabel: 'Pick more',
                  onAction: () => unawaited(requestAccess(ref, permission)),
                ),
                bottom: AppSpacing.sm,
              ),
            if (!showsFolders)
              layout.box(
                SearchField(
                  controller: _search,
                  hintText: folder == null ? 'Search videos' : 'Search in ${folder.name}',
                  onChanged: (_) => setState(() => _limit = _pageSize),
                ),
              ),
            if (folder == null)
              SliverToBoxAdapter(
                child: ChipBar(
                  gutter: layout.gutter,
                  children: [
                    for (final tab in _VideoTab.values)
                      AppFilterChip(
                        label: switch (tab) {
                          _VideoTab.all => 'All',
                          _VideoTab.folders => 'By folder',
                          _VideoTab.favorites => 'Favorites',
                        },
                        selected: _tab == tab,
                        onSelected: () => _show(tab),
                      ),
                  ],
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xs)),
            if (showsFolders) _folders(layout) else _videos(layout),
          ];
        },
      ),
    );
  }

  Widget _folders(PageLayout layout) {
    return ref.watch(foldersByTypeProvider(MediaType.video)).when(
          loading: () => layout.box(LoadingSkeleton(gridColumns: layout.columns(150, min: 2))),
          error: (_, _) => LoadErrorSliver(
            onRetry: () => ref.invalidate(foldersByTypeProvider(MediaType.video)),
          ),
          data: (folders) => folders.isEmpty
              ? const EmptyLibrary(icon: Icons.folder_outlined, what: 'video folders')
              : CoverGrid(
                  layout: layout,
                  itemCount: folders.length,
                  itemBuilder: (_, i) {
                    final f = folders[i];
                    return FolderTile(
                      folderId: f.id,
                      name: f.displayName,
                      caption: AppFormatters.count(f.itemCount, 'item'),
                      type: MediaType.video,
                      onTap: () =>
                          _show(_VideoTab.folders, folder: (id: f.id, name: f.displayName)),
                    );
                  },
                ),
        );
  }

  Widget _videos(PageLayout layout) {
    final searching = _search.text.trim().isNotEmpty;
    final columns = layout.columns(170, min: 2, max: 6);
    return MediaFeed(
      query: (
        type: MediaType.video,
        search: _search.text,
        favorites: _tab == _VideoTab.favorites,
        folderId: _folder?.id,
        album: null,
        artist: null,
        genre: null,
        playlistId: null,
        sortBy: _sort.name,
        ascending: _ascending,
        limit: _limit,
      ),
      loading: layout.box(LoadingSkeleton(gridColumns: _listView ? null : columns)),
      empty: searching
          ? PageMessage(child: NoMatches(query: _search.text.trim()))
          : _tab == _VideoTab.favorites
              ? const PageMessage(
                  child: AppEmptyState(
                    icon: Icons.favorite_border_rounded,
                    title: 'No favorite videos yet',
                    description: 'Open the menu on a video and choose Add to favorites.',
                  ),
                )
              : const EmptyLibrary(icon: Icons.movie_outlined, what: 'videos'),
      builder: (context, items) {
        _visible = items;
        return _listView ? _list(layout, items) : _grid(layout, items, columns);
      },
    );
  }

  void _tap(IndexedMediaItem item) =>
      _selected.isEmpty ? _open(item) : _toggle(item.file.contentUri);

  Widget _grid(PageLayout layout, List<IndexedMediaItem> items, int columns) {
    const gap = AppSpacing.sm;
    final cell = (layout.contentWidth - gap * (columns - 1)) / columns;
    return SliverPadding(
      padding: layout.padding,
      sliver: SliverGrid.builder(
        itemCount: items.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: gap,
          mainAxisSpacing: AppSpacing.xxs,
          mainAxisExtent: cell * 10 / 16 + MediaQuery.textScalerOf(context).scale(44) + 18,
        ),
        itemBuilder: (context, i) {
          final item = items[i];
          final f = item.file;
          final textTheme = Theme.of(context).textTheme;
          return Semantics(
            button: true,
            selected: _selected.contains(f.contentUri),
            child: InkWell(
              borderRadius: AppSpacing.borderRadiusMd,
              onTap: () => _tap(item),
              onLongPress: () => _toggle(f.contentUri),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: 16 / 10,
                    child: MediaThumb(
                      contentUri: f.contentUri,
                      type: MediaType.video,
                      durationMs: f.durationMs,
                      isFavorite: item.isFavorite,
                      selecting: _selected.isNotEmpty,
                      selected: _selected.contains(f.contentUri),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                f.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall,
                              ),
                              Text(
                                AppFormatters.formatBytes(f.sizeBytes),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (_selected.isEmpty) MoreButton(onPressed: () => _showActions(item)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _list(PageLayout layout, List<IndexedMediaItem> items) {
    return AdaptiveRows(
      layout: layout,
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        final f = item.file;
        final selected = _selected.contains(f.contentUri);
        return AppRow(
          rounded: true,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 8),
          selected: selected,
          leading: SizedBox(
            width: 84,
            height: 52,
            child: MediaThumb(
              contentUri: f.contentUri,
              type: MediaType.video,
              durationMs: _selected.isEmpty ? f.durationMs : null,
              borderRadius: AppSpacing.borderRadiusSm,
              selecting: _selected.isNotEmpty,
              selected: selected,
            ),
          ),
          title: f.title,
          subtitle: '${AppFormatters.formatBytes(f.sizeBytes)} in ${item.folderName}',
          subtitleLines: 1,
          trailing: _selected.isEmpty ? MoreButton(onPressed: () => _showActions(item)) : null,
          onTap: () => _tap(item),
          onLongPress: () => _toggle(f.contentUri),
        );
      },
    );
  }
}
