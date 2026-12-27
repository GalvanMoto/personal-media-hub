import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/converters.dart';
import '../../../core/database/daos/media_library_dao.dart';
import '../../../core/di/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/media_actions.dart';
import '../../../shared/widgets/app_bottom_navigation.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/glass.dart';
import '../../../shared/widgets/media_card.dart';
import '../../../shared/widgets/media_feed.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/storage_indicator.dart';
import '../../photos/presentation/photo_viewer_screen.dart';

/// What is new, where everything is, and whether anything needs the user.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals =
        ref.watch(indexedStorageTotalsProvider).asData?.value ?? IndexedStorageTotals.empty;
    final recent = ref.watch(recentlyAddedFilesProvider).asData?.value ?? const <MediaFileRow>[];

    return AppPage(
      title: AppFormatters.greetingForHour(DateTime.now().hour),
      scrollKey: const PageStorageKey<String>('home-scroll'),
      actions: [
        if (!AppBottomNavigation.showsSearch(context))
          RoundIconButton(
            icon: Icons.search_rounded,
            tooltip: 'Search library',
            onPressed: () => unawaited(context.push(AppRoutes.search)),
          ),
        RoundIconButton(
          icon: Icons.settings_outlined,
          tooltip: 'Settings',
          onPressed: () => unawaited(context.push(AppRoutes.settings)),
        ),
      ],
      slivers: (context, layout) => [
        layout.box(const _LibraryStatus()),
        layout.box(
          AdaptiveColumns(
            layout: layout,
            first: [
              if (recent.isNotEmpty) _RecentMosaic(files: recent),
              if (recent.isEmpty) _LibraryTiles(totals: totals),
            ],
            second: [
              if (recent.isNotEmpty) _LibraryTiles(totals: totals),
              _StorageCard(totals: totals),
            ],
          ),
        ),
      ],
    );
  }
}

/// The one thing the library needs from the user. Nothing at all once it is up to date:
/// new files are picked up by themselves, and a scan can be started in Settings.
class _LibraryStatus extends ConsumerWidget {
  const _LibraryStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;
    final sync = ref.watch(mediaSyncProvider);
    final permissions = ref.watch(permissionsProvider).asData?.value;
    final lastScanAt =
        ref.watch(appPreferencesProvider.select((p) => p.asData?.value.lastScanAtMs));
    if (permissions == null) return const SizedBox.shrink();

    if (sync.isScanning) {
      // Later scans only pick up changes and are over in a moment.
      if (lastScanAt != null) return const SizedBox.shrink();
      return _spaced(
        MediaCard(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 6, 6, AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      sync.totalCount > 0
                          ? 'Checking ${sync.scannedCount} of ${sync.totalCount} files'
                          : 'Looking for media',
                      style: textTheme.titleMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () => unawaited(ref.read(mediaSyncProvider.notifier).cancelScan()),
                    child: const Text('Stop'),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: LinearProgressIndicator(
                  value: sync.progress ?? (MediaQuery.disableAnimationsOf(context) ? 0 : null),
                  minHeight: 6,
                  borderRadius: AppSpacing.borderRadiusPill,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!permissions.any((p) => p.isMediaLibrary && p.allowsReading)) {
      return _spaced(
        MediaCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Bring your media in', style: textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Allow access to the videos, music and photos on this phone. '
                'They stay on the phone.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Allow access',
                isExpanded: true,
                onPressed: () => unawaited(requestAllAccess(ref)),
              ),
            ],
          ),
        ),
      );
    }

    final failed = sync.lastError != null;
    if (!failed && lastScanAt != null) return const SizedBox.shrink();
    return _spaced(
      AppGroup(
        children: [
          AppRow(
            icon: failed ? Icons.error_outline_rounded : Icons.sync_rounded,
            iconColor: failed ? surfaces.error : surfaces.success,
            title: failed ? "The last scan didn't finish" : 'Your library is ready to scan',
            subtitle: failed ? 'Some files may be missing.' : null,
            trailing: TextButton(
              onPressed: () => unawaited(ref.read(mediaSyncProvider.notifier).startFullScan()),
              child: Text(failed ? 'Try again' : 'Scan now'),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _spaced(Widget child) =>
      Padding(padding: const EdgeInsets.only(bottom: AppSpacing.md), child: child);
}

/// The newest files, with the latest one large.
class _RecentMosaic extends ConsumerWidget {
  const _RecentMosaic({required this.files});

  final List<MediaFileRow> files;

  void _open(BuildContext context, WidgetRef ref, MediaFileRow file) {
    if (file.mediaType != MediaType.image) {
      unawaited(openMedia(context, ref, contentUri: file.contentUri, mimeType: file.mimeType));
      return;
    }
    final photos = files.where((f) => f.mediaType == MediaType.image).toList(growable: false);
    unawaited(
      context.push(
        AppRoutes.photoViewer,
        extra: PhotoViewerArgs(items: photos, index: photos.indexOf(file), heroPrefix: 'home'),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Recently added'),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 2.0;
            final columns = constraints.maxWidth >= 560 ? 5 : 3;
            final cell = (constraints.maxWidth - gap * (columns - 1)) / columns;
            final slots = _slots(files.length, columns);
            final rows = slots.fold<int>(0, (m, s) => s.row + s.span > m ? s.row + s.span : m);
            return SizedBox(
              height: rows * cell + (rows - 1) * gap,
              child: Stack(
                children: [
                  for (final (i, s) in slots.indexed)
                    Positioned(
                      left: s.column * (cell + gap),
                      top: s.row * (cell + gap),
                      width: s.span * cell + (s.span - 1) * gap,
                      height: s.span * cell + (s.span - 1) * gap,
                      child: _tile(
                        context,
                        ref,
                        files[i],
                        size: s.span * cell,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _tile(BuildContext context, WidgetRef ref, MediaFileRow file, {required double size}) {
    final thumb = MediaThumb(
      contentUri: file.contentUri,
      type: file.mediaType,
      durationMs: file.durationMs,
      size: size,
      iconSize: size > 180 ? 40 : 26,
    );
    return Semantics(
      button: true,
      label: file.title,
      child: PressScale(
        child: GestureDetector(
          onTap: () => _open(context, ref, file),
          child: file.mediaType == MediaType.image
              ? Hero(tag: 'home-${file.id}', child: thumb)
              : thumb,
        ),
      ),
    );
  }

  /// A 2×2 tile followed by singles, using only rows that can be filled.
  static List<({int column, int row, int span})> _slots(int count, int columns) {
    final beside = (columns - 2) * 2;
    if (count < beside + 1) {
      return [for (var i = 0; i < count; i++) (column: i % columns, row: i ~/ columns, span: 1)];
    }
    final below = columns == 3 && count >= beside + 1 + columns ? columns : 0;
    return [
      (column: 0, row: 0, span: 2),
      for (var i = 0; i < beside; i++)
        (column: 2 + i % (columns - 2), row: i ~/ (columns - 2), span: 1),
      for (var i = 0; i < below; i++) (column: i, row: 2, span: 1),
    ];
  }
}

class _LibraryTiles extends StatelessWidget {
  const _LibraryTiles({required this.totals});

  final IndexedStorageTotals totals;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return AppGroup(
      title: 'Your library',
      children: [
        AppRow(
          icon: Icons.play_arrow_rounded,
          iconColor: surfaces.video,
          title: 'All videos',
          value: '${totals.videoCount}',
          showChevron: true,
          onTap: () => context.go(AppRoutes.videos),
        ),
        AppRow(
          icon: Icons.music_note_rounded,
          iconColor: surfaces.music,
          title: 'All songs',
          value: '${totals.audioCount}',
          showChevron: true,
          onTap: () => context.go(AppRoutes.audio),
        ),
        AppRow(
          icon: Icons.photo_rounded,
          iconColor: surfaces.photo,
          title: 'All photos',
          value: '${totals.imageCount}',
          showChevron: true,
          onTap: () => context.go(AppRoutes.photos),
        ),
        AppRow(
          icon: Icons.folder_rounded,
          iconColor: surfaces.folder,
          title: 'Folders',
          value: '${totals.folderCount}',
          showChevron: true,
          onTap: () => context.go(AppRoutes.browse),
        ),
      ],
    );
  }
}

class _StorageCard extends ConsumerWidget {
  const _StorageCard({required this.totals});

  final IndexedStorageTotals totals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = context.surfaces;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Storage'),
        MediaCard(
          padding: AppSpacing.cardPadding,
          onTap: () => unawaited(context.push(AppRoutes.settingsStorage)),
          child: ref.watch(deviceDiagnosticsProvider).when(
                loading: () => const AppSkeletonBox(height: 72),
                error: (_, _) => const StorageIndicator(totalBytes: 0, availableBytes: 0),
                data: (d) => StorageIndicator(
                  totalBytes: d.storageTotalBytes,
                  availableBytes: d.storageAvailableBytes,
                  shares: [
                    StorageShare('Videos', totals.videoBytes, surfaces.video),
                    StorageShare('Music', totals.audioBytes, surfaces.music),
                    StorageShare('Photos', totals.imageBytes, surfaces.photo),
                  ],
                ),
              ),
        ),
      ],
    );
  }
}
