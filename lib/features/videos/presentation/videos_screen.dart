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

enum _VideoTab { all, favorites, folders }
enum _VideoSort { dateModified, dateAdded, name, duration, size }

class VideosScreen extends ConsumerStatefulWidget {
  const VideosScreen({super.key});

  @override
  ConsumerState<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends ConsumerState<VideosScreen> {
  final TextEditingController _searchController = TextEditingController();
  _VideoTab _tab = _VideoTab.all;
  bool _isListView = false;
  _VideoSort _sort = _VideoSort.dateModified;
  bool _ascending = false;
  String? _selectedFolderId;
  int _limit = 60;
  final Set<String> _selectedUris = <String>{};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSelected(String uri) {
    setState(() {
      if (!_selectedUris.remove(uri)) _selectedUris.add(uri);
    });
  }

  Future<void> _requestVideoAccess() async {
    final permKey = ref.read(permissionsProvider.notifier).byKey('media_video')?.status.name ==
            'notApplicable'
        ? 'legacy_storage'
        : 'media_video';
    await ref.read(permissionsProvider.notifier).request(permKey);
    await ref.read(mediaSyncProvider.notifier).startFullScan();
  }

  Future<void> _deleteSelected(List<String> uris) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete videos?'),
        content: Text(
          'Android will display a system confirmation to permanently delete ${uris.length} item(s).',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Continue')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final deleted = await ref.read(systemPlatformServiceProvider).deleteMediaUris(uris);
    if (deleted) {
      await ref.read(mediaLibraryDaoProvider).markContentUrisMissing(uris);
      setState(_selectedUris.clear);
      unawaited(ref.read(mediaSyncProvider.notifier).startIncrementalScan());
    }
  }

  void _showItemActions(IndexedMediaItem item) {
    final f = item.file;
    RealActionSheet.show(
      context,
      title: f.title,
      subtitle: '${item.folderName} · ${f.mimeType} · ${AppFormatters.formatBytes(f.sizeBytes)}',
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
        RealActionItem(
          icon: Icons.delete_outline_rounded,
          label: 'Delete from device',
          isDestructive: true,
          onTap: () => unawaited(_deleteSelected([f.contentUri])),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final perms = ref.watch(permissionsProvider).asData?.value;
    final videoPerm = perms
        ?.where((p) => (p.key == 'media_video' || p.key == 'legacy_storage') && p.status.name != 'notApplicable')
        .firstOrNull;
    final hasAccess = videoPerm != null &&
        (videoPerm.status.name == 'granted' || videoPerm.status.name == 'limitedAccess');
    final isLimited = videoPerm?.status.name == 'limitedAccess';

    final stream = ref.watch(mediaLibraryDaoProvider).watchMediaPage(
          mediaType: MediaType.video,
          searchQuery: _searchController.text,
          favoritesOnly: _tab == _VideoTab.favorites,
          folderId: _selectedFolderId,
          sortBy: _sort.name,
          ascending: _ascending,
          limit: _limit,
        );
    final foldersAsync = ref.watch(foldersByTypeProvider(MediaType.video));
    final inSelection = _selectedUris.isNotEmpty;

    return Scaffold(
      body: Column(
        children: [
          AppHeader(
            title: 'Videos',
            subtitle: isLimited ? 'Selected videos only (limited access)' : 'Real Android MediaStore library',
            actions: [
              IconButton(
                tooltip: _isListView ? 'Grid view' : 'List view',
                icon: Icon(
                  _isListView ? Icons.grid_view_rounded : Icons.view_list_rounded,
                  color: surfaces.textPrimary,
                ),
                onPressed: () => setState(() => _isListView = !_isListView),
              ),
              IconButton(
                tooltip: 'Sort videos',
                icon: Icon(Icons.sort_rounded, color: surfaces.textPrimary),
                onPressed: () => SortSheet.show<_VideoSort>(
                  context,
                  title: 'Sort videos',
                  options: _VideoSort.values,
                  labelBuilder: (s) => switch (s) {
                    _VideoSort.dateModified => 'Date modified',
                    _VideoSort.dateAdded => 'Date added',
                    _VideoSort.name => 'Name',
                    _VideoSort.duration => 'Duration',
                    _VideoSort.size => 'Size',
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
                icon: Icons.video_library_outlined,
                title: 'Video Permission Required',
                description:
                    'Allow video access to index real videos from MediaStore. No files are copied.',
                actionLabel: videoPerm?.canRequestInApp == false
                    ? 'Open App Settings'
                    : 'Allow Video Access',
                onAction: () => videoPerm?.canRequestInApp == false
                    ? unawaited(ref.read(systemPlatformServiceProvider).openAppSettings())
                    : unawaited(_requestVideoAccess()),
                secondaryLabel: 'All Permissions',
                onSecondaryAction: () => context.push(AppRoutes.settingsPermissions),
              ),
            )
          else ...[
            if (isLimited)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
                child: MediaCard(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded, size: 16, color: surfaces.warning),
                      const SizedBox(width: AppSpacing.xs),
                      const Expanded(child: Text('Showing only user-selected videos.')),
                      TextButton(
                        onPressed: () => unawaited(_requestVideoAccess()),
                        child: const Text('Manage'),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
              child: SearchField(
                controller: _searchController,
                hintText: 'Search indexed videos…',
                onChanged: (_) => setState(() {}),
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                padding: AppSpacing.horizontalPadding,
                scrollDirection: Axis.horizontal,
                children: [
                  AppFilterChip(
                    label: _selectedFolderId == null ? 'All Videos' : 'Clear Folder Filter',
                    selected: _tab == _VideoTab.all,
                    onSelected: () => setState(() {
                      _tab = _VideoTab.all;
                      _selectedFolderId = null;
                    }),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  AppFilterChip(
                    label: 'Favorites',
                    icon: Icons.favorite_outline_rounded,
                    selected: _tab == _VideoTab.favorites,
                    onSelected: () => setState(() => _tab = _VideoTab.favorites),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  AppFilterChip(
                    label: 'Folders',
                    icon: Icons.folder_outlined,
                    selected: _tab == _VideoTab.folders,
                    onSelected: () => setState(() => _tab = _VideoTab.folders),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (inSelection)
              SelectionToolbar(
                selectedCount: _selectedUris.length,
                onClear: () => setState(_selectedUris.clear),
                actions: [
                  IconButton(
                    tooltip: 'Share selected',
                    icon: Icon(Icons.share_outlined, color: surfaces.textPrimary),
                    onPressed: () => unawaited(
                      ref.read(systemPlatformServiceProvider).shareContentUris(
                            uris: _selectedUris.toList(growable: false),
                            mimeType: 'video/*',
                            title: 'Share videos',
                          ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete selected',
                    icon: Icon(Icons.delete_outline_rounded, color: surfaces.error),
                    onPressed: () => unawaited(_deleteSelected(_selectedUris.toList(growable: false))),
                  ),
                ],
              ),
            Expanded(
              child: _tab == _VideoTab.folders
                  ? foldersAsync.when(
                      data: (folders) {
                        if (folders.isEmpty) {
                          return const AppEmptyState(
                            icon: Icons.folder_outlined,
                            title: 'No Video Folders',
                            description: 'Run a library scan from Home to index folders.',
                          );
                        }
                        return ListView.separated(
                          padding: AppSpacing.screenPadding,
                          itemCount: folders.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 4),
                          itemBuilder: (_, i) {
                            final f = folders[i];
                            return MediaCard(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                              onTap: () => setState(() {
                                _selectedFolderId = f.id;
                                _tab = _VideoTab.all;
                              }),
                              child: Row(
                                children: [
                                  Icon(Icons.video_library_outlined, color: surfaces.accent),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(f.displayName, style: Theme.of(context).textTheme.titleSmall!.copyWith(color: surfaces.textPrimary)),
                                        Text('${f.itemCount} videos · ${f.relativePath ?? f.displayName}', style: Theme.of(context).textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.chevron_right_rounded, color: surfaces.textTertiary),
                                ],
                              ),
                            );
                          },
                        );
                      },
                      loading: () => const LoadingSkeleton(itemCount: 4),
                      error: (err, _) => AppEmptyState(
                        icon: Icons.error_outline_rounded,
                        title: 'Folder Error',
                        description: '$err',
                      ),
                    )
                  : StreamBuilder<List<IndexedMediaItem>>(
                      stream: stream,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                          return LoadingSkeleton(isGrid: !_isListView, itemCount: 6);
                        }
                        if (snapshot.hasError) {
                          return AppEmptyState(
                            icon: Icons.error_outline_rounded,
                            title: 'Database Error',
                            description: '${snapshot.error}',
                          );
                        }
                        final items = snapshot.data ?? const <IndexedMediaItem>[];
                        if (items.isEmpty) {
                          return AppEmptyState(
                            icon: Icons.movie_outlined,
                            title: 'No Videos Found',
                            description:
                                'Scan your library to discover real video files from Android MediaStore.',
                            actionLabel: 'Scan Library Now',
                            onAction: () =>
                                unawaited(ref.read(mediaSyncProvider.notifier).startFullScan()),
                          );
                        }

                        if (_isListView) {
                          return ListView.separated(
                            key: const PageStorageKey<String>('videos-real-list'),
                            padding: AppSpacing.screenPadding,
                            itemCount: items.length + (items.length >= _limit ? 1 : 0),
                            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                            itemBuilder: (_, i) {
                              if (i == items.length) {
                                return TextButton(
                                  onPressed: () => setState(() => _limit += 60),
                                  child: const Text('Load more'),
                                );
                              }
                              final item = items[i];
                              final f = item.file;
                              final selected = _selectedUris.contains(f.contentUri);
                              return MediaCard(
                                selected: selected,
                                padding: const EdgeInsets.all(AppSpacing.xs),
                                onLongPress: () => _toggleSelected(f.contentUri),
                                onTap: () => inSelection
                                    ? _toggleSelected(f.contentUri)
                                    : _showItemActions(item),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 112,
                                      height: 64,
                                      child: RealThumbnail(
                                        contentUri: f.contentUri,
                                        mediaType: 'video',
                                        borderRadius: AppSpacing.borderRadiusSm,
                                        fallbackIcon: Icons.movie_outlined,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(f.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall!.copyWith(color: surfaces.textPrimary)),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${item.folderName} · ${f.durationMs != null ? AppFormatters.formatDuration(Duration(milliseconds: f.durationMs!)) : '--'} · ${AppFormatters.formatBytes(f.sizeBytes)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context).textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (item.isFavorite)
                                      Icon(Icons.favorite_rounded, size: 16, color: surfaces.secondary),
                                  ],
                                ),
                              );
                            },
                          );
                        }

                        return LayoutBuilder(
                          builder: (_, constraints) {
                            final cols = constraints.maxWidth >= 900 ? 4 : (constraints.maxWidth >= 600 ? 3 : 2);
                            return GridView.builder(
                              key: const PageStorageKey<String>('videos-real-grid'),
                              padding: AppSpacing.screenPadding,
                              itemCount: items.length,
                              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: cols,
                                mainAxisSpacing: AppSpacing.sm,
                                crossAxisSpacing: AppSpacing.sm,
                                childAspectRatio: 0.98,
                              ),
                              itemBuilder: (_, i) {
                                final item = items[i];
                                final f = item.file;
                                final selected = _selectedUris.contains(f.contentUri);
                                final res = (f.widthPx != null && f.heightPx != null && f.heightPx! > 0)
                                    ? '${f.widthPx}×${f.heightPx}'
                                    : null;
                                return MediaCard(
                                  selected: selected,
                                  onLongPress: () => _toggleSelected(f.contentUri),
                                  onTap: () => inSelection
                                      ? _toggleSelected(f.contentUri)
                                      : _showItemActions(item),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            RealThumbnail(
                                              contentUri: f.contentUri,
                                              mediaType: 'video',
                                              borderRadius: BorderRadius.zero,
                                              fallbackIcon: Icons.movie_outlined,
                                            ),
                                            if (f.durationMs != null && f.durationMs! > 0)
                                              Positioned(
                                                right: 6,
                                                bottom: 6,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black.withValues(alpha: 0.7),
                                                    borderRadius: AppSpacing.borderRadiusXs,
                                                  ),
                                                  child: Text(
                                                    AppFormatters.formatDuration(
                                                      Duration(milliseconds: f.durationMs!),
                                                    ),
                                                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
                                                  ),
                                                ),
                                              ),
                                            if (item.isFavorite)
                                              Positioned(
                                                left: 6,
                                                top: 6,
                                                child: Icon(Icons.favorite_rounded, size: 16, color: surfaces.secondary),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(AppSpacing.xs),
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
                                              '${res ?? item.folderName} · ${AppFormatters.formatBytes(f.sizeBytes)}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context).textTheme.labelSmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ],
      ),
    );
  }
}
