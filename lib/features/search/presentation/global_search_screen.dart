import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/media_models.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/media_hub_logo.dart';
import '../../../shared/widgets/search_field.dart';

const List<String> _searchSuggestions = [
  '4K',
  'FLAC',
  'HDR10',
  'Camera',
  'Favorites',
  'MP4',
];

class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  SearchCategory _category = SearchCategory.all;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _applyQuery(String query) {
    _controller.text = query;
    _controller.selection = TextSelection.fromPosition(TextPosition(offset: query.length));
    setState(() {});
    unawaited(ref.read(appPreferencesProvider.notifier).addRecentSearch(query));
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;
    final previewEnabled = ref.watch(previewDataEnabledProvider);
    final recentSearches =
        ref.watch(appPreferencesProvider).asData?.value.recentSearches ?? const <String>[];

    final videos = ref.watch(videosListProvider).asData?.value ?? const <VideoEntry>[];
    final tracks = ref.watch(audioTracksProvider).asData?.value ?? const <AudioEntry>[];
    final photos = ref.watch(photosListProvider).asData?.value ?? const <PhotoEntry>[];
    final albums = ref.watch(audioAlbumsProvider).asData?.value ?? const <AlbumEntry>[];
    final artists = ref.watch(audioArtistsProvider).asData?.value ?? const <ArtistEntry>[];
    final folders = ref.watch(allFoldersProvider).asData?.value ?? const <FolderEntry>[];
    final playlists = ref.watch(playlistsProvider).asData?.value ?? const <PlaylistSummary>[];

    final query = _controller.text.trim().toLowerCase();

    final results = <_SearchResult>[];
    if (query.isNotEmpty) {
      bool include(SearchCategory target) =>
          _category == SearchCategory.all || _category == target;

      if (include(SearchCategory.videos)) {
        for (final v in videos) {
          if (v.title.toLowerCase().contains(query) ||
              v.folderName.toLowerCase().contains(query) ||
              (v.resolution?.toLowerCase().contains(query) ?? false) ||
              (v.hdrTag?.toLowerCase().contains(query) ?? false)) {
            results.add(
              _SearchResult(
                category: 'Video',
                title: v.title,
                subtitle: '${v.folderName} · ${v.extension}',
                icon: Icons.movie_outlined,
                onTap: () => context.go(AppRoutes.videos),
              ),
            );
          }
        }
      }
      if (include(SearchCategory.audio)) {
        for (final t in tracks) {
          if (t.title.toLowerCase().contains(query) ||
              t.artist.toLowerCase().contains(query) ||
              t.album.toLowerCase().contains(query) ||
              t.codec.toLowerCase().contains(query)) {
            results.add(
              _SearchResult(
                category: 'Audio',
                title: t.title,
                subtitle: '${t.artist} · ${t.codec}',
                icon: Icons.music_note_outlined,
                onTap: () {
                  ref.read(playbackSessionProvider.notifier).selectTrack(t, queue: tracks);
                  context.go(AppRoutes.audio);
                },
              ),
            );
          }
        }
      }
      if (include(SearchCategory.photos)) {
        for (final p in photos) {
          if (p.title.toLowerCase().contains(query) ||
              p.albumName.toLowerCase().contains(query) ||
              p.format.toLowerCase().contains(query)) {
            results.add(
              _SearchResult(
                category: 'Photo',
                title: p.title,
                subtitle: '${p.albumName} · ${p.format}',
                icon: Icons.photo_outlined,
                onTap: () => unawaited(context.push(AppRoutes.photoViewer, extra: p)),
              ),
            );
          }
        }
      }
      if (include(SearchCategory.albums)) {
        for (final a in albums) {
          if (a.title.toLowerCase().contains(query) ||
              a.artist.toLowerCase().contains(query)) {
            results.add(
              _SearchResult(
                category: 'Album',
                title: a.title,
                subtitle: '${a.artist} · ${a.year}',
                icon: Icons.album_outlined,
                onTap: () => context.go(AppRoutes.audio),
              ),
            );
          }
        }
      }
      if (include(SearchCategory.artists)) {
        for (final a in artists) {
          if (a.name.toLowerCase().contains(query)) {
            results.add(
              _SearchResult(
                category: 'Artist',
                title: a.name,
                subtitle: '${a.trackCount} tracks',
                icon: Icons.person_outline_rounded,
                onTap: () => context.go(AppRoutes.audio),
              ),
            );
          }
        }
      }
      if (include(SearchCategory.folders)) {
        for (final f in folders) {
          if (f.name.toLowerCase().contains(query) ||
              f.pathLabel.toLowerCase().contains(query)) {
            results.add(
              _SearchResult(
                category: 'Folder',
                title: f.name,
                subtitle: f.pathLabel,
                icon: Icons.folder_outlined,
                onTap: () => context.go(AppRoutes.browse),
              ),
            );
          }
        }
      }
      if (include(SearchCategory.playlists)) {
        for (final p in playlists) {
          if (p.name.toLowerCase().contains(query)) {
            results.add(
              _SearchResult(
                category: 'Playlist',
                title: p.name,
                subtitle: '${p.kind} · ${p.itemCount} items',
                icon: Icons.queue_music_rounded,
                onTap: () => context.go(AppRoutes.audio),
              ),
            );
          }
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.md),
          child: SearchField(
            controller: _controller,
            hintText: 'Search videos, audio, photos, folders…',
            autofocus: true,
            onChanged: (_) => setState(() {}),
            onSubmitted: (value) {
              if (value.trim().isNotEmpty) {
                unawaited(ref.read(appPreferencesProvider.notifier).addRecentSearch(value));
              }
            },
          ),
        ),
      ),
      body: Column(
        children: [
          if (previewEnabled)
            PreviewModeBanner(
              onDisable: () => unawaited(
                ref.read(appPreferencesProvider.notifier).setPreviewDataEnabled(false),
              ),
            ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
              scrollDirection: Axis.horizontal,
              itemCount: SearchCategory.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
              itemBuilder: (_, i) {
                final cat = SearchCategory.values[i];
                return AppFilterChip(
                  label: cat.label,
                  selected: _category == cat,
                  onSelected: () => setState(() => _category = cat),
                );
              },
            ),
          ),
          Expanded(
            child: query.isEmpty
                ? ListView(
                    padding: AppSpacing.screenPadding,
                    children: [
                      if (recentSearches.isNotEmpty) ...[
                        Row(
                          children: [
                            Expanded(
                              child: Text('Recent searches', style: textTheme.titleSmall),
                            ),
                            TextButton(
                              onPressed: () => unawaited(
                                ref.read(appPreferencesProvider.notifier).clearRecentSearches(),
                              ),
                              child: const Text('Clear'),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        ...recentSearches.map(
                          (item) => ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                            leading: Icon(Icons.history_rounded, color: surfaces.textTertiary, size: 20),
                            title: Text(item, style: textTheme.bodyLarge),
                            onTap: () => _applyQuery(item),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      Text('Suggestions', style: textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: _searchSuggestions
                            .map(
                              (s) => AppFilterChip(
                                label: s,
                                selected: false,
                                onSelected: () => _applyQuery(s),
                              ),
                            )
                            .toList(growable: false),
                      ),
                      if (!previewEnabled) ...[
                        const SizedBox(height: AppSpacing.xl),
                        Text(
                          'FTS5 local database indexing will power global search once '
                          'Phase 3 connects Android MediaStore.',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ],
                  )
                : results.isEmpty
                    ? AppEmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No Results Found',
                        description: previewEnabled
                            ? 'No preview entries matched "$query" in ${_category.label}.'
                            : 'No local media is indexed yet. Search connects to Drift FTS5 in Phase 3.',
                      )
                    : ListView.separated(
                        padding: AppSpacing.screenPadding,
                        itemCount: results.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (_, i) {
                          final r = results[i];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: surfaces.surfaceElevated,
                                borderRadius: AppSpacing.borderRadiusSm,
                              ),
                              child: Icon(r.icon, color: surfaces.accent, size: 20),
                            ),
                            title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                              '${r.category} · ${r.subtitle}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Icon(Icons.chevron_right_rounded, color: surfaces.textTertiary),
                            onTap: r.onTap,
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _SearchResult {
  const _SearchResult({
    required this.category,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String category;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
}
