import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/converters.dart';
import '../../../core/di/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/search_field.dart';

enum _SearchFilter { all, videos, audio, photos, folders, playlists }

/// Debounced global search querying REAL Drift SQLite indexed media records.
class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  _SearchFilter _filter = _SearchFilter.all;
  bool _searching = false;
  int _generation = 0;

  List<MediaFileRow> _mediaResults = const <MediaFileRow>[];
  List<MediaFolderRow> _folderResults = const <MediaFolderRow>[];
  List<PlaylistRow> _playlistResults = const <PlaylistRow>[];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() {
        _searching = false;
        _mediaResults = const <MediaFileRow>[];
        _folderResults = const <MediaFolderRow>[];
        _playlistResults = const <PlaylistRow>[];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 220), () {
      unawaited(_executeSearch(value));
    });
  }

  Future<void> _executeSearch(String query) async {
    final token = ++_generation;
    setState(() => _searching = true);
    final dao = ref.read(mediaLibraryDaoProvider);

    final mediaType = switch (_filter) {
      _SearchFilter.videos => MediaType.video,
      _SearchFilter.audio => MediaType.audio,
      _SearchFilter.photos => MediaType.image,
      _ => null,
    };

    final mediaFuture = (_filter == _SearchFilter.folders || _filter == _SearchFilter.playlists)
        ? Future.value(const <MediaFileRow>[])
        : dao.searchMedia(query: query, type: mediaType);
    final folderFuture = (_filter == _SearchFilter.all || _filter == _SearchFilter.folders)
        ? dao.searchFolders(query)
        : Future.value(const <MediaFolderRow>[]);
    final playlistFuture = (_filter == _SearchFilter.all || _filter == _SearchFilter.playlists)
        ? dao.searchPlaylists(query)
        : Future.value(const <PlaylistRow>[]);

    final media = await mediaFuture;
    final folders = await folderFuture;
    final playlists = await playlistFuture;

    if (!mounted || token != _generation) return;
    setState(() {
      _searching = false;
      _mediaResults = media;
      _folderResults = folders;
      _playlistResults = playlists;
    });
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;
    final recent = ref.watch(appPreferencesProvider).asData?.value.recentSearches ?? const <String>[];
    final hasQuery = _controller.text.trim().isNotEmpty;
    final totalHits = _mediaResults.length + _folderResults.length + _playlistResults.length;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.md),
          child: SearchField(
            controller: _controller,
            hintText: 'Search indexed videos, audio, photos…',
            autofocus: true,
            onChanged: _onQueryChanged,
            onSubmitted: (q) {
              if (q.trim().isNotEmpty) {
                unawaited(ref.read(appPreferencesProvider.notifier).addRecentSearch(q));
                unawaited(_executeSearch(q));
              }
            },
          ),
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
              scrollDirection: Axis.horizontal,
              itemCount: _SearchFilter.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
              itemBuilder: (_, i) {
                final f = _SearchFilter.values[i];
                return AppFilterChip(
                  label: f.name[0].toUpperCase() + f.name.substring(1),
                  selected: _filter == f,
                  onSelected: () {
                    setState(() => _filter = f);
                    if (hasQuery) unawaited(_executeSearch(_controller.text));
                  },
                );
              },
            ),
          ),
          if (_searching) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: !hasQuery
                ? ListView(
                    padding: AppSpacing.screenPadding,
                    children: [
                      if (recent.isEmpty)
                        const AppEmptyState(
                          icon: Icons.search_rounded,
                          title: 'Search Local Library',
                          description: 'Queries your real indexed Drift SQLite database across videos, audio, photos, folders, and playlists.',
                        )
                      else ...[
                        Row(
                          children: [
                            Expanded(child: Text('Recent searches', style: textTheme.titleSmall)),
                            TextButton(
                              onPressed: () => unawaited(
                                ref.read(appPreferencesProvider.notifier).clearRecentSearches(),
                              ),
                              child: const Text('Clear'),
                            ),
                          ],
                        ),
                        ...recent.map(
                          (q) => ListTile(
                            leading: Icon(Icons.history_rounded, color: surfaces.textTertiary),
                            title: Text(q),
                            onTap: () {
                              _controller.text = q;
                              unawaited(_executeSearch(q));
                            },
                          ),
                        ),
                      ],
                    ],
                  )
                : (!_searching && totalHits == 0)
                    ? AppEmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No Results Found',
                        description: 'Nothing in your indexed library matched "${_controller.text.trim()}".',
                      )
                    : ListView(
                        padding: AppSpacing.screenPadding,
                        children: [
                          ..._mediaResults.map(
                            (m) => ListTile(
                              leading: Icon(
                                switch (m.mediaType) {
                                  MediaType.video => Icons.movie_outlined,
                                  MediaType.audio => Icons.music_note_outlined,
                                  MediaType.image => Icons.photo_outlined,
                                },
                                color: surfaces.accent,
                              ),
                              title: Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                '${m.mediaType.storageKey.toUpperCase()} · ${AppFormatters.formatBytes(m.sizeBytes)}',
                              ),
                              onTap: () => unawaited(
                                ref.read(systemPlatformServiceProvider).openWithSystem(
                                      contentUri: m.contentUri,
                                      mimeType: m.mimeType,
                                    ),
                              ),
                            ),
                          ),
                          ..._folderResults.map(
                            (f) => ListTile(
                              leading: Icon(Icons.folder_outlined, color: surfaces.warning),
                              title: Text(f.displayName),
                              subtitle: Text('Folder · ${f.itemCount} items'),
                              onTap: () => context.go(AppRoutes.browse),
                            ),
                          ),
                          ..._playlistResults.map(
                            (p) => ListTile(
                              leading: Icon(Icons.queue_music_rounded, color: surfaces.secondary),
                              title: Text(p.name),
                              subtitle: const Text('Playlist'),
                              onTap: () => context.go(AppRoutes.audio),
                            ),
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}
