import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/database/converters.dart';
import '../../core/database/daos/media_library_dao.dart';
import '../../core/di/providers.dart';
import '../../core/platform/generated/system_api.g.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/formatters.dart';
import '../media_actions.dart';
import 'action_sheets.dart';
import 'app_empty_state.dart';
import 'app_page.dart';
import 'gallery_grid.dart';
import 'glass.dart';
import 'real_thumbnail.dart';

/// What a list of media shows. Compared by value, so a rebuild with the same query
/// keeps the running database subscription.
typedef MediaQueryArgs = ({
  MediaType type,
  String search,
  bool favorites,
  String? folderId,
  String? album,
  String? artist,
  String? genre,
  String? playlistId,
  String sortBy,
  bool ascending,
  int limit,
});

extension MediaQueryStream on MediaLibraryDao {
  Stream<List<IndexedMediaItem>> watchQuery(MediaQueryArgs q, {int? limit}) => watchMediaPage(
        mediaType: q.type,
        searchQuery: q.search,
        favoritesOnly: q.favorites,
        folderId: q.folderId,
        album: q.album,
        artist: q.artist,
        genre: q.genre,
        playlistId: q.playlistId,
        sortBy: q.sortBy,
        ascending: q.ascending,
        limit: limit ?? q.limit,
      );
}

/// Live list of media as a sliver. Keeps showing the previous items while a changed
/// query loads, so typing or loading more never flashes.
class MediaFeed extends ConsumerStatefulWidget {
  const MediaFeed({
    required this.query,
    required this.builder,
    required this.loading,
    required this.empty,
    super.key,
  });

  final MediaQueryArgs query;
  final Widget Function(BuildContext context, List<IndexedMediaItem> items) builder;
  final Widget loading;
  final Widget empty;

  @override
  ConsumerState<MediaFeed> createState() => _MediaFeedState();
}

class _MediaFeedState extends ConsumerState<MediaFeed> {
  late Stream<List<IndexedMediaItem>> _stream = _open();

  Stream<List<IndexedMediaItem>> _open() {
    final items = ref.read(mediaLibraryDaoProvider).watchQuery(widget.query);
    final type = widget.query.type;
    if (type == MediaType.audio) return items;
    // Pages load several screens ahead, so these are known before they are scrolled to.
    final shown = ref.read(shownThumbnailsProvider);
    final platform = ref.read(systemPlatformServiceProvider);
    return items.map((page) {
      unawaited(
        shown.findSmall(platform, page.map((i) => i.file.contentUri), type.storageKey),
      );
      return page;
    });
  }

  @override
  void didUpdateWidget(MediaFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) _stream = _open();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<IndexedMediaItem>>(
      stream: _stream,
      builder: (context, snapshot) {
        final items = snapshot.data;
        if (snapshot.hasError) {
          return LoadErrorSliver(onRetry: () => setState(() => _stream = _open()));
        }
        if (items == null) return widget.loading;
        if (items.isEmpty) return widget.empty;
        return widget.builder(context, items);
      },
    );
  }
}

/// Headings and picture shapes for a gallery of [items]. Kept while the items stay the
/// same, so a tap or a pinch does not lay out thousands of pictures again.
class GalleryItems {
  List<IndexedMediaItem>? _items;
  DateTime? _day;
  bool _dated = false;
  List<GallerySection> sections = const [];
  List<double> aspects = const [];

  /// With [dated], items have to be sorted by date, so each date is one unbroken run.
  void show(List<IndexedMediaItem> items, {required bool dated}) {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    if (identical(items, _items) && _day == day && _dated == dated) return;
    _items = items;
    _day = day;
    _dated = dated;
    aspects = [for (final item in items) aspectOf(item.file)];
    if (!dated) {
      sections = [(title: null, count: items.length)];
      return;
    }
    final runs = <GallerySection>[];
    DateTime? last;
    for (final item in items) {
      final at = DateTime.fromMillisecondsSinceEpoch(item.file.dateModifiedMs);
      final sameDay =
          last != null && at.year == last.year && at.month == last.month && at.day == last.day;
      last = at;
      final title = sameDay ? runs.last.title : AppFormatters.formatDateGroup(at, now);
      if (runs.isNotEmpty && runs.last.title == title) {
        runs.last = (title: title, count: runs.last.count + 1);
      } else {
        runs.add((title: title, count: 1));
      }
    }
    sections = runs;
  }

  static double aspectOf(MediaFileRow file) {
    final width = file.widthPx ?? 0;
    final height = file.heightPx ?? 0;
    if (width > 0 && height > 0) return width / height;
    return file.mediaType == MediaType.video ? 16 / 9 : 1;
  }
}

/// Same message and way out wherever part of the library cannot be read.
class LoadErrorSliver extends StatelessWidget {
  const LoadErrorSliver({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => PageMessage(
        child: AppEmptyState(
          icon: Icons.error_outline_rounded,
          title: "This list didn't load",
          description: 'Your files are safe. Try loading it again.',
          accentColor: context.surfaces.error,
          actionLabel: 'Try again',
          onAction: onRetry,
        ),
      );
}

/// Shown in place of a library the app is not allowed to read yet.
class AccessGate extends ConsumerWidget {
  const AccessGate({
    required this.permission,
    required this.icon,
    required this.color,
    required this.what,
    required this.description,
    super.key,
  });

  final PermissionEntryDto? permission;
  final IconData icon;
  final Color color;

  /// "videos", "music" or "photos".
  final String what;
  final String description;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final needsSettings = permission?.canRequestInApp == false;
    return PageMessage(
      child: AppEmptyState(
        icon: icon,
        accentColor: color,
        title: 'Allow access to your $what',
        description: needsSettings
            ? 'Access is turned off. Open Settings, then Permissions, to turn it on.'
            : description,
        actionLabel: needsSettings ? 'Open Settings' : 'Allow access',
        onAction: () => requestAccess(ref, permission),
      ),
    );
  }
}

/// The library has no files of this kind, or is still being read.
class EmptyLibrary extends ConsumerWidget {
  const EmptyLibrary({required this.icon, required this.what, super.key});

  final IconData icon;
  final String what;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scanning = ref.watch(mediaSyncProvider.select((s) => s.isScanning));
    return PageMessage(
      child: AppEmptyState(
        icon: icon,
        title: scanning ? 'Looking for $what' : 'No $what here yet',
        description: scanning
            ? 'They show up here as they are found.'
            : 'New $what on this phone show up here. Scan now if something is missing.',
        actionLabel: scanning ? null : 'Scan now',
        onAction: () => ref.read(mediaSyncProvider.notifier).startFullScan(),
      ),
    );
  }
}

/// Artwork with everything drawn on top of it: length, favourite and selection.
class MediaThumb extends StatelessWidget {
  const MediaThumb({
    required this.contentUri,
    required this.type,
    this.borderRadius = BorderRadius.zero,
    this.durationMs,
    this.caption,
    this.size,
    this.height,
    this.isFavorite = false,
    this.selecting = false,
    this.selected = false,
    this.iconSize = 26,
    super.key,
  });

  final String contentUri;
  final MediaType type;
  final BorderRadius borderRadius;
  final int? durationMs;

  /// Name along the bottom edge, for tiles large enough to read it on.
  final String? caption;

  /// Width of the tile, so it loads a picture that is just sharp enough.
  final double? size;

  /// Height of the tile, when it is not square.
  final double? height;
  final bool isFavorite;
  final bool selecting;
  final bool selected;
  final double iconSize;

  static IconData iconFor(MediaType type) => switch (type) {
        MediaType.video => Icons.movie_outlined,
        MediaType.audio => Icons.music_note_rounded,
        MediaType.image => Icons.image_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final duration = durationMs;
    final caption = this.caption;
    final width = size;
    final small = width != null && width < 90;
    final length = duration == null || duration <= 0 || (width != null && width < 56)
        ? null
        : DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: AppSpacing.borderRadiusPill,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: small ? 5 : 7, vertical: small ? 1 : 2),
              child: Text(
                AppFormatters.formatDuration(Duration(milliseconds: duration)),
                style: Theme.of(context).textTheme.labelSmall!.copyWith(color: Colors.white),
              ),
            ),
          );
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedScale(
          scale: selected ? 0.9 : 1,
          duration: AppMotion.effective(context, AppMotion.medium),
          curve: AppMotion.elastic,
          child: RealThumbnail(
            contentUri: contentUri,
            mediaType: type.storageKey,
            borderRadius: borderRadius,
            fallbackIcon: iconFor(type),
            iconSize: iconSize,
            size: width == null ? null : math.max(width, height ?? 0),
          ),
        ),
        if (caption != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0xB3000000)],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 24, 6, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium!
                            .copyWith(color: Colors.white),
                      ),
                    ),
                    if (length != null) ...[const SizedBox(width: 6), length],
                  ],
                ),
              ),
            ),
          )
        else if (length != null)
          Positioned(right: small ? 3 : 6, bottom: small ? 3 : 6, child: length),
        if (isFavorite && !selecting)
          Positioned(
            left: 6,
            top: caption == null ? null : 6,
            bottom: caption == null ? 6 : null,
            child: const Icon(
              Icons.favorite_rounded,
              size: 15,
              color: Colors.white,
              shadows: [Shadow(blurRadius: 6)],
            ),
          ),
        if (selecting)
          Positioned(
            top: 6,
            right: 6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? surfaces.accent : Colors.black.withValues(alpha: 0.35),
                border: Border.all(color: selected ? surfaces.accent : Colors.white, width: 1.5),
              ),
              child: SizedBox.square(
                dimension: 20,
                child:
                    selected ? Icon(Icons.check_rounded, size: 15, color: surfaces.onAccent) : null,
              ),
            ),
          ),
      ],
    );
  }
}

/// Folder shown as its newest picture with a name and count beneath.
class FolderTile extends ConsumerWidget {
  const FolderTile({
    required this.folderId,
    required this.name,
    required this.caption,
    required this.type,
    required this.onTap,
    super.key,
  });

  final String folderId;
  final String name;
  final String caption;
  final MediaType type;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cover = ref.watch(folderCoverProvider((type: type, folderId: folderId))).asData?.value;
    return CoverTile(
      title: name,
      caption: caption,
      onTap: onTap,
      cover: cover == null
          ? ColoredBox(
              color: context.surfaces.surfaceHigh,
              child: Icon(Icons.folder_rounded, color: context.surfaces.folder, size: 34),
            )
          : MediaThumb(
              contentUri: cover.file.contentUri,
              type: type,
              size: 190,
            ),
    );
  }
}

/// Square cover with two lines beneath. Lay out with [CoverGrid].
class CoverTile extends StatelessWidget {
  const CoverTile({
    required this.title,
    required this.caption,
    required this.cover,
    required this.onTap,
    super.key,
  });

  final String title;
  final String caption;
  final Widget cover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      child: PressScale(
        scale: 0.95,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppSpacing.borderRadiusLg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(aspectRatio: 1, child: cover),
              const SizedBox(height: AppSpacing.xs),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall,
              ),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grid of [CoverTile]s sized for the width and the user's text size.
class CoverGrid extends StatelessWidget {
  const CoverGrid({
    required this.layout,
    required this.itemCount,
    required this.itemBuilder,
    super.key,
  });

  final PageLayout layout;
  final int itemCount;
  final NullableIndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    final columns = layout.columns(150, min: 2);
    const gap = AppSpacing.md;
    final cell = (layout.contentWidth - gap * (columns - 1)) / columns;
    return SliverPadding(
      padding: layout.padding,
      sliver: SliverGrid.builder(
        itemCount: itemCount,
        itemBuilder: itemBuilder,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: gap,
          mainAxisSpacing: AppSpacing.xs,
          mainAxisExtent: cell + MediaQuery.textScalerOf(context).scale(44) + 16,
        ),
      ),
    );
  }
}

/// The floating bar for picked items, shared by Videos, Music and Photos.
class MediaSelectionBar extends StatelessWidget {
  const MediaSelectionBar({
    required this.count,
    required this.onClear,
    required this.onSelectAll,
    required this.onShare,
    this.onAddToPlaylist,
    this.onDelete,
    this.onMore,
    super.key,
  });

  final int count;
  final VoidCallback onClear;
  final VoidCallback onSelectAll;
  final VoidCallback onShare;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onDelete;

  /// The full menu, when a single item is picked.
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => SelectionBar(
        count: count,
        onClear: onClear,
        actions: [
          IconButton(
            tooltip: 'Select all',
            onPressed: onSelectAll,
            icon: const Icon(Icons.select_all_rounded),
          ),
          if (onAddToPlaylist != null)
            IconButton(
              tooltip: 'Add to playlist',
              onPressed: onAddToPlaylist,
              icon: const Icon(Icons.playlist_add_rounded),
            ),
          IconButton(
            tooltip: 'Share',
            onPressed: onShare,
            icon: const Icon(Icons.share_outlined),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Delete',
              onPressed: onDelete,
              color: context.surfaces.error,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          if (onMore != null) MoreButton(onPressed: onMore!),
        ],
      );
}

/// Opens the menu for one item.
class MoreButton extends StatelessWidget {
  const MoreButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'More',
        onPressed: onPressed,
        visualDensity: VisualDensity.compact,
        icon: Icon(Icons.more_vert_rounded, size: 20, color: context.surfaces.textSecondary),
      );
}
