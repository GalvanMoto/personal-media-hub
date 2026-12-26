import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/router/app_routes.dart';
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

enum _PhotoViewMode { timeline, albums, folders, favorites }

class PhotosScreen extends ConsumerStatefulWidget {
  const PhotosScreen({super.key});

  @override
  ConsumerState<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends ConsumerState<PhotosScreen> {
  final TextEditingController _searchController = TextEditingController();
  _PhotoViewMode _mode = _PhotoViewMode.timeline;
  final Set<String> _selectedIds = <String>{};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSelection(String id) {
    setState(() {
      if (!_selectedIds.remove(id)) _selectedIds.add(id);
    });
  }

  void _showNote(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final previewEnabled = ref.watch(previewDataEnabledProvider);
    final photosAsync = ref.watch(photosListProvider);
    final albumsAsync = ref.watch(photoAlbumsProvider);
    final inSelection = _selectedIds.isNotEmpty;

    return Scaffold(
      body: Column(
        children: [
          AppHeader(
            title: 'Photos',
            subtitle: previewEnabled ? 'Showing isolated UI preview data' : 'Gallery & lossless optimizer',
            actions: [
              IconButton(
                tooltip: 'Photo search',
                icon: Icon(Icons.search_rounded, color: surfaces.textPrimary),
                onPressed: () => context.push(AppRoutes.search),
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
              hintText: 'Filter photos or albums…',
              onChanged: (_) => setState(() {}),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              scrollDirection: Axis.horizontal,
              children: [
                AppFilterChip(
                  label: 'Timeline',
                  selected: _mode == _PhotoViewMode.timeline,
                  onSelected: () => setState(() => _mode = _PhotoViewMode.timeline),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppFilterChip(
                  label: 'Albums',
                  selected: _mode == _PhotoViewMode.albums,
                  onSelected: () => setState(() => _mode = _PhotoViewMode.albums),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppFilterChip(
                  label: 'Folders',
                  icon: Icons.folder_outlined,
                  selected: _mode == _PhotoViewMode.folders,
                  onSelected: () => setState(() => _mode = _PhotoViewMode.folders),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppFilterChip(
                  label: 'Favorites',
                  icon: Icons.favorite_outline_rounded,
                  selected: _mode == _PhotoViewMode.favorites,
                  onSelected: () => setState(() => _mode = _PhotoViewMode.favorites),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (inSelection)
            SelectionToolbar(
              selectedCount: _selectedIds.length,
              onClear: () => setState(_selectedIds.clear),
              onSelectAll: () {
                final items = photosAsync.asData?.value ?? const <PhotoEntry>[];
                setState(() => _selectedIds.addAll(items.map((p) => p.id)));
              },
              actions: [
                IconButton(
                  tooltip: 'Optimize images (Phase 4)',
                  icon: Icon(Icons.compress_rounded, color: surfaces.textSecondary),
                  onPressed: () => _showNote('Lossless image optimization arrives in Phase 4.'),
                ),
                IconButton(
                  tooltip: 'Share (Phase 6)',
                  icon: Icon(Icons.share_outlined, color: surfaces.textSecondary),
                  onPressed: () => _showNote('Android Sharesheet integration arrives in Phase 6.'),
                ),
              ],
            ),
          Expanded(
            child: _mode == _PhotoViewMode.albums || _mode == _PhotoViewMode.folders
                ? albumsAsync.when(
                    data: (albums) {
                      if (albums.isEmpty) {
                        return AppEmptyState(
                          icon: Icons.photo_album_outlined,
                          title: 'No Photo Albums Indexed',
                          description:
                              'Gallery albums and folder scanning arrive in Phase 4.',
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
                        key: PageStorageKey<String>('photos-${_mode.name}'),
                        padding: AppSpacing.screenPadding,
                        itemCount: albums.length,
                        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xxs),
                        itemBuilder: (_, i) => FolderTile(
                          folder: albums[i],
                          onTap: () => setState(() => _mode = _PhotoViewMode.timeline),
                        ),
                      );
                    },
                    loading: () => const LoadingSkeleton(itemCount: 4),
                    error: (err, _) => AppEmptyState(
                      icon: Icons.error_outline_rounded,
                      title: 'Album Error',
                      description: '$err',
                    ),
                  )
                : photosAsync.when(
                    data: (allPhotos) {
                      if (allPhotos.isEmpty) {
                        return AppEmptyState(
                          icon: Icons.photo_library_outlined,
                          title: 'No Photos Indexed Yet',
                          description:
                              'Timeline grouping, EXIF inspection, duplicate detection, and lossless '
                              'optimization arrive in Phase 4.',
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

                      final q = _searchController.text.trim().toLowerCase();
                      final filtered = allPhotos.where((p) {
                        if (_mode == _PhotoViewMode.favorites && !p.isFavorite) return false;
                        if (q.isNotEmpty) {
                          return p.title.toLowerCase().contains(q) ||
                              p.albumName.toLowerCase().contains(q) ||
                              p.format.toLowerCase().contains(q);
                        }
                        return true;
                      }).toList();

                      if (filtered.isEmpty) {
                        return const AppEmptyState(
                          icon: Icons.filter_list_off_rounded,
                          title: 'No Matching Photos',
                          description: 'Try clearing the filter or search text.',
                        );
                      }

                      // Timeline grouping
                      final now = DateTime(2026, 12, 26);
                      final groups = <String, List<PhotoEntry>>{};
                      for (final p in filtered) {
                        final label = AppFormatters.formatDateGroup(p.takenAt, now);
                        groups.putIfAbsent(label, () => <PhotoEntry>[]).add(p);
                      }

                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = constraints.maxWidth >= 700 ? 5 : 3;
                          return ListView(
                            key: PageStorageKey<String>('photos-${_mode.name}'),
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              0,
                              AppSpacing.md,
                              AppSpacing.xl,
                            ),
                            children: groups.entries.map((entry) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                                    child: Text(
                                      entry.key,
                                      style: Theme.of(context).textTheme.titleSmall!.copyWith(
                                            color: surfaces.textPrimary,
                                          ),
                                    ),
                                  ),
                                  GridView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    itemCount: entry.value.length,
                                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: cols,
                                      mainAxisSpacing: 4,
                                      crossAxisSpacing: 4,
                                    ),
                                    itemBuilder: (_, idx) {
                                      final photo = entry.value[idx];
                                      final selected = _selectedIds.contains(photo.id);
                                      return GestureDetector(
                                        onLongPress: () => _toggleSelection(photo.id),
                                        onTap: () {
                                          if (inSelection) {
                                            _toggleSelection(photo.id);
                                          } else {
                                            unawaited(
                                              context.push(AppRoutes.photoViewer, extra: photo),
                                            );
                                          }
                                        },
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Hero(
                                              tag: 'photo-${photo.id}',
                                              child: ArtworkSurface(
                                                tone: photo.artwork,
                                                borderRadius: AppSpacing.borderRadiusSm,
                                                iconSize: 22,
                                                showPreviewTag: photo.isPreview,
                                              ),
                                            ),
                                            if (photo.isFavorite && !inSelection)
                                              const Positioned(
                                                bottom: 5,
                                                right: 5,
                                                child: Icon(
                                                  Icons.favorite_rounded,
                                                  size: 14,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            if (inSelection)
                                              Container(
                                                decoration: BoxDecoration(
                                                  borderRadius: AppSpacing.borderRadiusSm,
                                                  border: Border.all(
                                                    color: selected
                                                        ? surfaces.accent
                                                        : Colors.transparent,
                                                    width: 2.5,
                                                  ),
                                                  color: selected
                                                      ? surfaces.accent.withValues(alpha: 0.22)
                                                      : Colors.transparent,
                                                ),
                                                alignment: Alignment.topLeft,
                                                padding: const EdgeInsets.all(5),
                                                child: Icon(
                                                  selected
                                                      ? Icons.check_circle_rounded
                                                      : Icons.radio_button_unchecked_rounded,
                                                  size: 18,
                                                  color: selected ? surfaces.accent : Colors.white,
                                                ),
                                              ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                ],
                              );
                            }).toList(growable: false),
                          );
                        },
                      );
                    },
                    loading: () => const LoadingSkeleton(isGrid: true, itemCount: 6),
                    error: (err, _) => AppEmptyState(
                      icon: Icons.error_outline_rounded,
                      title: 'Unable to Load Photos',
                      description: '$err',
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
