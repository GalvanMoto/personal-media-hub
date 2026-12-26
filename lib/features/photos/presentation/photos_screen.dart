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

enum _PhotoMode { timeline, albums, favorites }

class PhotosScreen extends ConsumerStatefulWidget {
  const PhotosScreen({super.key});

  @override
  ConsumerState<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends ConsumerState<PhotosScreen> {
  final TextEditingController _searchController = TextEditingController();
  _PhotoMode _mode = _PhotoMode.timeline;
  String? _selectedFolderId;
  int _limit = 120;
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

  Future<void> _requestPhotoAccess() async {
    final permKey = ref.read(permissionsProvider.notifier).byKey('media_images')?.status.name ==
            'notApplicable'
        ? 'legacy_storage'
        : 'media_images';
    await ref.read(permissionsProvider.notifier).request(permKey);
    await ref.read(mediaSyncProvider.notifier).startFullScan();
  }

  Future<void> _deleteSelected(List<String> uris) async {
    final deleted = await ref.read(systemPlatformServiceProvider).deleteMediaUris(uris);
    if (deleted) {
      await ref.read(mediaLibraryDaoProvider).markContentUrisMissing(uris);
      setState(_selectedUris.clear);
      unawaited(ref.read(mediaSyncProvider.notifier).startIncrementalScan());
    }
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final perms = ref.watch(permissionsProvider).asData?.value;
    final imgPerm = perms
        ?.where((p) => (p.key == 'media_images' || p.key == 'legacy_storage') && p.status.name != 'notApplicable')
        .firstOrNull;
    final hasAccess = imgPerm != null &&
        (imgPerm.status.name == 'granted' || imgPerm.status.name == 'limitedAccess');
    final isLimited = imgPerm?.status.name == 'limitedAccess';

    final stream = ref.watch(mediaLibraryDaoProvider).watchMediaPage(
          mediaType: MediaType.image,
          searchQuery: _searchController.text,
          favoritesOnly: _mode == _PhotoMode.favorites,
          folderId: _selectedFolderId,
          sortBy: 'dateModified',
          ascending: false,
          limit: _limit,
        );
    final foldersAsync = ref.watch(foldersByTypeProvider(MediaType.image));
    final inSelection = _selectedUris.isNotEmpty;

    return Scaffold(
      body: Column(
        children: [
          AppHeader(
            title: 'Photos',
            subtitle: isLimited ? 'Selected photos only (limited access)' : 'Real device photo gallery',
            actions: [
              IconButton(
                tooltip: 'Search photos',
                icon: Icon(Icons.search_rounded, color: surfaces.textPrimary),
                onPressed: () => context.push(AppRoutes.search),
              ),
            ],
          ),
          if (!hasAccess)
            Expanded(
              child: AppEmptyState(
                icon: Icons.photo_library_outlined,
                title: 'Photo Permission Required',
                description:
                    'Allow photo access to browse real images, albums, and EXIF metadata. '
                    'Android partial photo selection is supported.',
                actionLabel: imgPerm?.canRequestInApp == false
                    ? 'Open App Settings'
                    : 'Allow Photo Access',
                onAction: () => imgPerm?.canRequestInApp == false
                    ? unawaited(ref.read(systemPlatformServiceProvider).openAppSettings())
                    : unawaited(_requestPhotoAccess()),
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
                      const Expanded(child: Text('Limited photo access active.')),
                      TextButton(
                        onPressed: () => unawaited(_requestPhotoAccess()),
                        child: const Text('Select more'),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
              child: SearchField(
                controller: _searchController,
                hintText: 'Search photo filenames or albums…',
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
                    label: _selectedFolderId == null ? 'Timeline' : 'Clear Folder',
                    selected: _mode == _PhotoMode.timeline,
                    onSelected: () => setState(() {
                      _mode = _PhotoMode.timeline;
                      _selectedFolderId = null;
                    }),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  AppFilterChip(
                    label: 'Albums / Folders',
                    selected: _mode == _PhotoMode.albums,
                    onSelected: () => setState(() => _mode = _PhotoMode.albums),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  AppFilterChip(
                    label: 'Favorites',
                    icon: Icons.favorite_outline_rounded,
                    selected: _mode == _PhotoMode.favorites,
                    onSelected: () => setState(() => _mode = _PhotoMode.favorites),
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
                            mimeType: 'image/*',
                            title: 'Share photos',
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
              child: _mode == _PhotoMode.albums
                  ? foldersAsync.when(
                      data: (folders) {
                        if (folders.isEmpty) {
                          return const AppEmptyState(
                            icon: Icons.photo_album_outlined,
                            title: 'No Photo Albums',
                            description: 'Run a scan from Home to index real photo folders.',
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
                                _mode = _PhotoMode.timeline;
                              }),
                              child: Row(
                                children: [
                                  Icon(Icons.photo_album_outlined, color: surfaces.info),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(f.displayName, style: Theme.of(context).textTheme.titleSmall!.copyWith(color: surfaces.textPrimary)),
                                        Text('${f.itemCount} photos · ${f.relativePath ?? f.displayName}', style: Theme.of(context).textTheme.bodySmall),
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
                      error: (e, _) => AppEmptyState(icon: Icons.error_outline_rounded, title: 'Album Error', description: '$e'),
                    )
                  : StreamBuilder<List<IndexedMediaItem>>(
                      stream: stream,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                          return const LoadingSkeleton(isGrid: true, itemCount: 9);
                        }
                        final items = snapshot.data ?? const <IndexedMediaItem>[];
                        if (items.isEmpty) {
                          return AppEmptyState(
                            icon: Icons.photo_library_outlined,
                            title: _mode == _PhotoMode.favorites ? 'No Favorite Photos' : 'No Photos Found',
                            description: _mode == _PhotoMode.favorites
                                ? 'Open a photo and tap Favorite to bookmark it.'
                                : 'Scan your library to discover real images from MediaStore.',
                            actionLabel: _mode == _PhotoMode.favorites ? null : 'Scan Library Now',
                            onAction: _mode == _PhotoMode.favorites
                                ? null
                                : () => unawaited(ref.read(mediaSyncProvider.notifier).startFullScan()),
                          );
                        }

                        final now = DateTime.now();
                        final groups = <String, List<IndexedMediaItem>>{};
                        for (final item in items) {
                          final label = AppFormatters.formatDateGroup(
                            DateTime.fromMillisecondsSinceEpoch(item.file.dateModifiedMs),
                            now,
                          );
                          groups.putIfAbsent(label, () => <IndexedMediaItem>[]).add(item);
                        }

                        return LayoutBuilder(
                          builder: (_, constraints) {
                            final cols = constraints.maxWidth >= 700 ? 5 : 3;
                            return ListView(
                              key: PageStorageKey<String>('photos-real-${_mode.name}'),
                              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xl),
                              children: [
                                ...groups.entries.map((entry) {
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                                        child: Text(
                                          entry.key,
                                          style: Theme.of(context).textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                                        ),
                                      ),
                                      GridView.builder(
                                        shrinkWrap: true,
                                        physics: const NeverScrollableScrollPhysics(),
                                        itemCount: entry.value.length,
                                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: cols,
                                          mainAxisSpacing: 3,
                                          crossAxisSpacing: 3,
                                        ),
                                        itemBuilder: (_, idx) {
                                          final item = entry.value[idx];
                                          final selected = _selectedUris.contains(item.file.contentUri);
                                          return GestureDetector(
                                            onLongPress: () => _toggleSelected(item.file.contentUri),
                                            onTap: () => inSelection
                                                ? _toggleSelected(item.file.contentUri)
                                                : unawaited(context.push(AppRoutes.photoViewer, extra: item)),
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                Hero(
                                                  tag: 'photo-${item.file.id}',
                                                  child: RealThumbnail(
                                                    contentUri: item.file.contentUri,
                                                    mediaType: 'image',
                                                    borderRadius: AppSpacing.borderRadiusXs,
                                                    fallbackIcon: Icons.photo_outlined,
                                                  ),
                                                ),
                                                if (item.isFavorite && !inSelection)
                                                  const Positioned(
                                                    right: 4,
                                                    bottom: 4,
                                                    child: Icon(Icons.favorite_rounded, size: 14, color: Colors.white),
                                                  ),
                                                if (inSelection)
                                                  Container(
                                                    decoration: BoxDecoration(
                                                      borderRadius: AppSpacing.borderRadiusXs,
                                                      border: Border.all(
                                                        color: selected ? surfaces.accent : Colors.transparent,
                                                        width: 2.5,
                                                      ),
                                                      color: selected ? surfaces.accent.withValues(alpha: 0.25) : Colors.transparent,
                                                    ),
                                                    alignment: Alignment.topLeft,
                                                    padding: const EdgeInsets.all(4),
                                                    child: Icon(
                                                      selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                                      size: 18,
                                                      color: selected ? surfaces.accent : Colors.white,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  );
                                }),
                                if (items.length >= _limit)
                                  TextButton(
                                    onPressed: () => setState(() => _limit += 120),
                                    child: const Text('Load more photos'),
                                  ),
                              ],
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
