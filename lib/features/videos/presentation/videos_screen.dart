import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/models/media_models.dart';
import '../../../shared/widgets/app_bottom_navigation.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/folder_tile.dart';
import '../../../shared/widgets/media_hub_logo.dart';
import '../../../shared/widgets/search_field.dart';
import '../../../shared/widgets/sort_bottom_sheet.dart';
import '../../../shared/widgets/video_card.dart';

enum _VideoTab { all, recent, played, favorites, folders }

class VideosScreen extends ConsumerStatefulWidget {
  const VideosScreen({super.key});

  @override
  ConsumerState<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends ConsumerState<VideosScreen> {
  final TextEditingController _searchController = TextEditingController();
  _VideoTab _tab = _VideoTab.all;
  bool _isListView = false;
  SortConfig<VideoSortField> _sort = const SortConfig(
    field: VideoSortField.dateAdded,
    ascending: false,
  );
  VideoFilterConfig _filter = const VideoFilterConfig();
  final Set<String> _selectedIds = <String>{};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<VideoEntry> _applyQuery(List<VideoEntry> source) {
    final q = _searchController.text.trim().toLowerCase();
    var list = source.where((v) {
      if (_tab == _VideoTab.played && !v.hasResumeProgress) return false;
      if (_tab == _VideoTab.favorites && !v.isFavorite) return false;
      if (_filter.favoritesOnly && !v.isFavorite) return false;
      if (_filter.fileTypes.isNotEmpty && !_filter.fileTypes.contains(v.extension)) {
        return false;
      }
      if (_filter.resolutions.isNotEmpty &&
          (v.resolution == null || !_filter.resolutions.contains(v.resolution))) {
        return false;
      }
      if (_filter.folders.isNotEmpty && !_filter.folders.contains(v.folderName)) {
        return false;
      }
      if (q.isNotEmpty) {
        final match = v.title.toLowerCase().contains(q) ||
            v.folderName.toLowerCase().contains(q) ||
            v.extension.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      final cmp = switch (_sort.field) {
        VideoSortField.name => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        VideoSortField.dateAdded => a.dateAdded.compareTo(b.dateAdded),
        VideoSortField.dateModified => a.dateModified.compareTo(b.dateModified),
        VideoSortField.duration => a.duration.compareTo(b.duration),
        VideoSortField.size => a.sizeBytes.compareTo(b.sizeBytes),
      };
      return _sort.ascending ? cmp : -cmp;
    });

    if (_tab == _VideoTab.recent && _sort.field == VideoSortField.dateAdded) {
      list = list.reversed.take(10).toList();
    }

    return list;
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _showVideoActions(VideoEntry video) {
    MediaActionSheet.show(
      context,
      title: video.title,
      subtitle: '${video.folderName} · ${video.extension} · '
          '${AppFormatters.formatDuration(video.duration)} · '
          '${AppFormatters.formatBytes(video.sizeBytes)}',
      actions: [
        MediaActionItem(
          icon: Icons.play_arrow_rounded,
          label: 'Play with Media3',
          trailingBadge: 'Phase 3',
          onTap: () => _showNote('Media3 video playback engine starts in Phase 3.'),
        ),
        const MediaActionItem(
          icon: Icons.share_outlined,
          label: 'Share via Android Sharesheet',
          trailingBadge: 'Phase 6',
        ),
        const MediaActionItem(
          icon: Icons.cast_rounded,
          label: 'Cast to TV / DLNA',
          trailingBadge: 'Phase 6',
        ),
        const MediaActionItem(
          icon: Icons.smart_display_outlined,
          label: 'Upload to YouTube (Private)',
          trailingBadge: 'Phase 5',
        ),
        MediaActionItem(
          icon: Icons.info_outline_rounded,
          label: 'File details',
          onTap: () => _showNote(
            '${video.title}\nResolution: ${video.resolution ?? 'Unknown'}'
            '${video.hdrTag != null ? ' (${video.hdrTag})' : ''}\n'
            'Size: ${AppFormatters.formatBytes(video.sizeBytes)}',
          ),
        ),
      ],
    );
  }

  void _showNote(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openFilterSheet(List<VideoEntry> allVideos) async {
    final availableTypes = allVideos.map((v) => v.extension).toSet().toList()..sort();
    final availableRes = allVideos
        .map((v) => v.resolution)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    final availableFolders = allVideos.map((v) => v.folderName).toSet().toList()..sort();

    final result = await showModalBottomSheet<VideoFilterConfig>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _VideoFilterSheet(
        initial: _filter,
        fileTypes: availableTypes,
        resolutions: availableRes,
        folders: availableFolders,
      ),
    );
    if (result != null && mounted) {
      setState(() => _filter = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final animationsEnabled = ref.watch(animationsEnabledProvider);
    final previewEnabled = ref.watch(previewDataEnabledProvider);
    final videosAsync = ref.watch(videosListProvider);
    final allFoldersAsync = ref.watch(allFoldersProvider);
    final inSelectionMode = _selectedIds.isNotEmpty;

    return Scaffold(
      body: Column(
        children: [
          AppHeader(
            title: 'Videos',
            subtitle: previewEnabled ? 'Showing isolated UI preview data' : 'Local video library',
            actions: [
              IconButton(
                tooltip: _isListView ? 'Switch to grid' : 'Switch to list',
                icon: Icon(
                  _isListView ? Icons.grid_view_rounded : Icons.view_list_rounded,
                  color: surfaces.textPrimary,
                ),
                onPressed: () => setState(() => _isListView = !_isListView),
              ),
              IconButton(
                tooltip: 'Sort videos',
                icon: Icon(Icons.sort_rounded, color: surfaces.textPrimary),
                onPressed: () => SortBottomSheet.show<VideoSortField>(
                  context,
                  title: 'Sort videos',
                  options: VideoSortField.values,
                  labelBuilder: (field) => switch (field) {
                    VideoSortField.name => 'Name',
                    VideoSortField.dateAdded => 'Date added',
                    VideoSortField.dateModified => 'Date modified',
                    VideoSortField.duration => 'Duration',
                    VideoSortField.size => 'Size',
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
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: SearchField(
              controller: _searchController,
              hintText: 'Search videos or folders…',
              onChanged: (_) => setState(() {}),
              trailing: videosAsync.maybeWhen(
                data: (list) => IconButton(
                  tooltip: 'Filter videos',
                  icon: Badge(
                    isLabelVisible: !_filter.isEmpty,
                    label: Text('${_filter.activeCount}'),
                    child: Icon(
                      Icons.tune_rounded,
                      size: 20,
                      color: _filter.isEmpty ? surfaces.textSecondary : surfaces.accent,
                    ),
                  ),
                  onPressed: () => unawaited(_openFilterSheet(list)),
                ),
                orElse: () => null,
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
                  label: 'All',
                  selected: _tab == _VideoTab.all,
                  onSelected: () => setState(() => _tab = _VideoTab.all),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppFilterChip(
                  label: 'Recently Added',
                  selected: _tab == _VideoTab.recent,
                  onSelected: () => setState(() => _tab = _VideoTab.recent),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppFilterChip(
                  label: 'Recently Played',
                  selected: _tab == _VideoTab.played,
                  onSelected: () => setState(() => _tab = _VideoTab.played),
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
          if (inSelectionMode)
            SelectionToolbar(
              selectedCount: _selectedIds.length,
              onClear: () => setState(_selectedIds.clear),
              onSelectAll: () {
                final items = videosAsync.asData?.value ?? const <VideoEntry>[];
                setState(() => _selectedIds.addAll(_applyQuery(items).map((v) => v.id)));
              },
              actions: [
                IconButton(
                  tooltip: 'Bulk actions arrive in Phase 3/6',
                  icon: Icon(Icons.share_outlined, color: surfaces.textSecondary),
                  onPressed: () => _showNote('Multi-share via Android Sharesheet arrives in Phase 6.'),
                ),
              ],
            ),
          Expanded(
            child: _tab == _VideoTab.folders
                ? allFoldersAsync.when(
                    data: (folders) {
                      final videoFolders = folders
                          .where((f) => f.mediaType?.name == 'video')
                          .toList(growable: false);
                      if (videoFolders.isEmpty) {
                        return AppEmptyState(
                          icon: Icons.video_library_outlined,
                          title: 'No Video Folders Indexed',
                          description:
                              'MediaStore folder discovery starts in Phase 3. '
                              'Toggle UI Preview Data from Home to inspect the layout.',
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
                      return ListView.separated(
                        key: const PageStorageKey<String>('videos-folders'),
                        padding: AppSpacing.screenPadding,
                        itemCount: videoFolders.length,
                        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xxs),
                        itemBuilder: (_, i) => FolderTile(
                          folder: videoFolders[i],
                          onTap: () => _showNote('Folder browsing opens indexed clips in Phase 3.'),
                        ),
                      );
                    },
                    loading: () => const LoadingSkeleton(itemCount: 4),
                    error: (err, _) => AppEmptyState(
                      icon: Icons.error_outline_rounded,
                      title: 'Folder Error',
                      description: '$err',
                    ),
                  )
                : videosAsync.when(
                    data: (allVideos) {
                      if (allVideos.isEmpty) {
                        return AppEmptyState(
                          icon: Icons.movie_outlined,
                          title: 'No Videos Indexed Yet',
                          description:
                              'Your local videos are not scanned yet. '
                              'MediaStore indexing and Media3 SurfaceView playback arrive in Phase 3.',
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

                      final filtered = _applyQuery(allVideos);
                      if (filtered.isEmpty) {
                        return AppEmptyState(
                          icon: Icons.filter_list_off_rounded,
                          title: 'No Matching Videos',
                          description: 'Try clearing your search or active filters.',
                          actionLabel: 'Reset filters',
                          onAction: () => setState(() {
                            _searchController.clear();
                            _filter = const VideoFilterConfig();
                            _tab = _VideoTab.all;
                          }),
                        );
                      }

                      if (_isListView) {
                        return ListView.separated(
                          key: const PageStorageKey<String>('videos-list'),
                          padding: AppSpacing.screenPadding,
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                          itemBuilder: (_, i) {
                            final video = filtered[i];
                            return VideoCard(
                              video: video,
                              isList: true,
                              selectionMode: inSelectionMode,
                              selected: _selectedIds.contains(video.id),
                              animationsEnabled: animationsEnabled,
                              onLongPress: () => _toggleSelection(video.id),
                              onTap: () => inSelectionMode
                                  ? _toggleSelection(video.id)
                                  : _showVideoActions(video),
                              onMoreTap: () => _showVideoActions(video),
                            );
                          },
                        );
                      }

                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = constraints.maxWidth >= 900
                              ? 4
                              : (constraints.maxWidth >= 600 ? 3 : 2);
                          return GridView.builder(
                            key: const PageStorageKey<String>('videos-grid'),
                            padding: AppSpacing.screenPadding,
                            itemCount: filtered.length,
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: cols,
                              mainAxisSpacing: AppSpacing.sm,
                              crossAxisSpacing: AppSpacing.sm,
                              childAspectRatio: 1.02,
                            ),
                            itemBuilder: (_, i) {
                              final video = filtered[i];
                              return VideoCard(
                                video: video,
                                selectionMode: inSelectionMode,
                                selected: _selectedIds.contains(video.id),
                                animationsEnabled: animationsEnabled,
                                onLongPress: () => _toggleSelection(video.id),
                                onTap: () => inSelectionMode
                                    ? _toggleSelection(video.id)
                                    : _showVideoActions(video),
                                onMoreTap: () => _showVideoActions(video),
                              );
                            },
                          );
                        },
                      );
                    },
                    loading: () => Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.sm),
                      child: LoadingSkeleton(isGrid: !_isListView, itemCount: 6),
                    ),
                    error: (err, _) => AppEmptyState(
                      icon: Icons.error_outline_rounded,
                      title: 'Unable to Load Videos',
                      description: '$err',
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _VideoFilterSheet extends StatefulWidget {
  const _VideoFilterSheet({
    required this.initial,
    required this.fileTypes,
    required this.resolutions,
    required this.folders,
  });

  final VideoFilterConfig initial;
  final List<String> fileTypes;
  final List<String> resolutions;
  final List<String> folders;

  @override
  State<_VideoFilterSheet> createState() => _VideoFilterSheetState();
}

class _VideoFilterSheetState extends State<_VideoFilterSheet> {
  late Set<String> _types;
  late Set<String> _resolutions;
  late Set<String> _folders;
  late bool _favoritesOnly;

  @override
  void initState() {
    super.initState();
    _types = Set<String>.from(widget.initial.fileTypes);
    _resolutions = Set<String>.from(widget.initial.resolutions);
    _folders = Set<String>.from(widget.initial.folders);
    _favoritesOnly = widget.initial.favoritesOnly;
  }

  void _toggle(Set<String> set, String value) {
    setState(() {
      if (!set.remove(value)) set.add(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Filter Videos', style: textTheme.titleLarge)),
                  TextButton(
                    onPressed: () => setState(() {
                      _types.clear();
                      _resolutions.clear();
                      _folders.clear();
                      _favoritesOnly = false;
                    }),
                    child: const Text('Clear'),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Favorites only'),
                value: _favoritesOnly,
                onChanged: (v) => setState(() => _favoritesOnly = v),
              ),
              if (widget.fileTypes.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text('File type', style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: widget.fileTypes
                      .map(
                        (t) => AppFilterChip(
                          label: t,
                          selected: _types.contains(t),
                          onSelected: () => _toggle(_types, t),
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
              if (widget.resolutions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text('Resolution', style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: widget.resolutions
                      .map(
                        (r) => AppFilterChip(
                          label: r,
                          selected: _resolutions.contains(r),
                          onSelected: () => _toggle(_resolutions, r),
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
              if (widget.folders.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text('Folder', style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: widget.folders
                      .map(
                        (f) => AppFilterChip(
                          label: f,
                          selected: _folders.contains(f),
                          onSelected: () => _toggle(_folders, f),
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(
                    VideoFilterConfig(
                      fileTypes: _types,
                      resolutions: _resolutions,
                      folders: _folders,
                      favoritesOnly: _favoritesOnly,
                    ),
                  ),
                  child: const Text('Apply Filters'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
