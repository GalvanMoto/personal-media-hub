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
import '../../../shared/media_actions.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/media_feed.dart';
import '../../../shared/widgets/search_field.dart';
import '../../../shared/widgets/section_header.dart';
import '../../file_manager/presentation/browse_screen.dart';
import '../../photos/presentation/photo_viewer_screen.dart';

enum _SearchFilter { all, videos, music, photos, folders, playlists }

/// Searches the whole library as you type.
class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  _SearchFilter _filter = _SearchFilter.all;
  int _generation = 0;

  /// The query the results below belong to; null until the first answer arrives.
  String? _answered;
  bool _failed = false;
  List<MediaFileRow> _files = const <MediaFileRow>[];
  List<MediaFolderRow> _folders = const <MediaFolderRow>[];
  List<PlaylistRow> _playlists = const <PlaylistRow>[];

  String get _query => _controller.text.trim();

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    setState(() {
      if (_query.isEmpty) {
        _generation++;
        _answered = null;
      }
    });
    if (_query.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 220), () => unawaited(_run()));
  }

  Future<void> _run() async {
    final query = _query;
    if (query.isEmpty) return;
    final token = ++_generation;
    final dao = ref.read(mediaLibraryDaoProvider);
    final wantsFiles = _filter != _SearchFilter.folders && _filter != _SearchFilter.playlists;
    final all = _filter == _SearchFilter.all;
    try {
      final files = wantsFiles
          ? await dao.searchMedia(
              query: query,
              type: switch (_filter) {
                _SearchFilter.videos => MediaType.video,
                _SearchFilter.music => MediaType.audio,
                _SearchFilter.photos => MediaType.image,
                _ => null,
              },
            )
          : const <MediaFileRow>[];
      final folders = all || _filter == _SearchFilter.folders
          ? await dao.searchFolders(query)
          : const <MediaFolderRow>[];
      final playlists = all || _filter == _SearchFilter.playlists
          ? await dao.searchPlaylists(query)
          : const <PlaylistRow>[];
      if (!mounted || token != _generation) return;
      setState(() {
        _answered = query;
        _failed = false;
        _files = files;
        _folders = folders;
        _playlists = playlists;
      });
    } catch (_) {
      if (!mounted || token != _generation) return;
      setState(() {
        _answered = query;
        _failed = true;
      });
    }
  }

  /// Opening a result is what makes a search worth remembering.
  void _remember() =>
      unawaited(ref.read(appPreferencesProvider.notifier).addRecentSearch(_query));

  void _openFile(MediaFileRow file) {
    _remember();
    if (file.mediaType != MediaType.image) {
      unawaited(
        openMedia(
          context,
          ref,
          contentUri: file.contentUri,
          mimeType: file.mimeType,
          showPlayer: true,
        ),
      );
      return;
    }
    final photos = _files.where((f) => f.mediaType == MediaType.image).toList(growable: false);
    unawaited(
      context.push(
        AppRoutes.photoViewer,
        extra: PhotoViewerArgs(items: photos, index: photos.indexOf(file), heroPrefix: 'search'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recent =
        ref.watch(appPreferencesProvider).asData?.value.recentSearches ?? const <String>[];
    return AppPage(
      title: 'Search',
      maxContentWidth: AppSpacing.readableWidth,
      slivers: (context, layout) => [
        layout.box(
          SearchField(
            controller: _controller,
            hintText: 'Videos, music, photos, folders',
            autofocus: true,
            onChanged: _onChanged,
            onSubmitted: (_) {
              if (_query.isEmpty) return;
              _remember();
              unawaited(_run());
            },
          ),
        ),
        if (_query.isEmpty)
          ..._start(layout, recent)
        else ...[
          SliverToBoxAdapter(
            child: ChipBar(
              gutter: layout.gutter,
              children: [
                for (final f in _SearchFilter.values)
                  AppFilterChip(
                    label: f.name[0].toUpperCase() + f.name.substring(1),
                    selected: _filter == f,
                    onSelected: () {
                      setState(() => _filter = f);
                      unawaited(_run());
                    },
                  ),
              ],
            ),
          ),
          ..._results(layout),
        ],
      ],
    );
  }

  List<Widget> _start(PageLayout layout, List<String> recent) {
    if (recent.isEmpty) {
      return const [
        PageMessage(
          child: AppEmptyState(
            icon: Icons.search_rounded,
            title: 'Find anything on this phone',
            description: 'Type a file name, song, artist, folder or playlist.',
          ),
        ),
      ];
    }
    return [
      layout.box(
        SectionHeader(
          title: 'Recent searches',
          actionLabel: 'Clear',
          onAction: () =>
              unawaited(ref.read(appPreferencesProvider.notifier).clearRecentSearches()),
        ),
        top: AppSpacing.sm,
      ),
      layout.box(
        AppGroup(
          children: [
            for (final q in recent)
              AppRow(
                icon: Icons.history_rounded,
                title: q,
                onTap: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  _controller.text = q;
                  setState(() {});
                  unawaited(_run());
                },
              ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _results(PageLayout layout) {
    if (_answered == null) return [layout.box(const LoadingSkeleton())];
    if (_failed) return [LoadErrorSliver(onRetry: () => unawaited(_run()))];
    if (_files.isEmpty && _folders.isEmpty && _playlists.isEmpty) {
      return [PageMessage(child: NoMatches(query: _answered ?? _query))];
    }
    final surfaces = context.surfaces;
    const rowPadding = EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 8);
    return [
      if (_playlists.isNotEmpty || _folders.isNotEmpty)
        layout.box(
          AppGroup(
            children: [
              for (final p in _playlists)
                AppRow(
                  icon: Icons.queue_music_rounded,
                  iconColor: surfaces.music,
                  title: p.name,
                  subtitle: 'Playlist',
                  showChevron: true,
                  onTap: () {
                    _remember();
                    ref.read(libraryTargetProvider.notifier).open(
                          LibraryTarget(type: MediaType.audio, name: p.name, playlistId: p.id),
                        );
                    context.go(AppRoutes.audio);
                  },
                ),
              for (final f in _folders)
                AppRow(
                  icon: Icons.folder_rounded,
                  iconColor: surfaces.folder,
                  title: f.displayName,
                  subtitle: AppFormatters.count(f.itemCount, 'item'),
                  showChevron: true,
                  onTap: () {
                    _remember();
                    unawaited(
                      openLibraryFolder(context, ref, folderId: f.id, name: f.displayName),
                    );
                  },
                ),
            ],
          ),
          top: AppSpacing.xs,
          bottom: AppSpacing.sm,
        ),
      AdaptiveRows(
        layout: layout,
        itemCount: _files.length,
        itemBuilder: (context, i) {
          final f = _files[i];
          final kind = switch (f.mediaType) {
            MediaType.video => 'Video',
            MediaType.audio => 'Song',
            MediaType.image => 'Photo',
          };
          return AppRow(
            rounded: true,
            padding: rowPadding,
            leading: SizedBox.square(
              dimension: 48,
              child: MediaThumb(
                contentUri: f.contentUri,
                type: f.mediaType,
                borderRadius: f.mediaType == MediaType.audio
                    ? AppSpacing.borderRadiusSm
                    : BorderRadius.zero,
                iconSize: 22,
              ),
            ),
            title: f.title,
            subtitle: '$kind, ${AppFormatters.formatBytes(f.sizeBytes)}',
            subtitleLines: 1,
            onTap: () => _openFile(f),
          );
        },
      ),
    ];
  }
}
