import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/converters.dart';
import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/widgets/action_sheets.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/glass.dart';
import '../../../shared/widgets/media_feed.dart';
import '../../../shared/media_actions.dart';
import '../../../shared/widgets/section_header.dart';

/// Shows a library folder in the tab for the kind of media it mostly holds.
Future<void> openLibraryFolder(
  BuildContext context,
  WidgetRef ref, {
  required String folderId,
  required String name,
}) async {
  final target = ref.read(libraryTargetProvider.notifier);
  final type = await ref.read(mediaLibraryDaoProvider).mainTypeOfFolder(folderId);
  if (!context.mounted) return;
  if (type == null) {
    showMessage(context, 'This folder has no media in it any more.');
    return;
  }
  target.open(LibraryTarget(type: type, name: name, folderId: folderId));
  context.go(
    switch (type) {
      MediaType.video => AppRoutes.videos,
      MediaType.audio => AppRoutes.audio,
      MediaType.image => AppRoutes.photos,
    },
  );
}

/// Files in folders the user has opened to the app, and the library's own folders.
class BrowseScreen extends ConsumerStatefulWidget {
  const BrowseScreen({super.key});

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  SafFolderDto? _root;

  /// Folders from the root down to the one on screen. The root has no address of its own.
  final List<({String name, String? uri})> _path = <({String name, String? uri})>[];
  List<SafEntryDto> _entries = const <SafEntryDto>[];
  bool _loading = false;
  bool _failed = false;
  int _request = 0;

  Future<void> _addFolder() async {
    final picked = await ref.read(systemPlatformServiceProvider).pickSafFolder();
    if (picked == null || !mounted) return;
    ref.invalidate(safFoldersProvider);
    await _openRoot(picked);
  }

  Future<void> _openRoot(SafFolderDto root) {
    setState(() {
      _root = root;
      _path
        ..clear()
        ..add((name: root.displayName, uri: null));
    });
    return _load();
  }

  Future<void> _openFolder(SafEntryDto entry) {
    setState(() => _path.add((name: entry.name, uri: entry.uri)));
    return _load();
  }

  void _goUp() {
    if (_path.length <= 1) {
      setState(() {
        _root = null;
        _path.clear();
        _entries = const <SafEntryDto>[];
        _request++;
      });
      return;
    }
    setState(_path.removeLast);
    unawaited(_load());
  }

  /// Reads the folder on screen. A slower answer for a folder already left is dropped.
  Future<void> _load({bool quiet = false}) async {
    final root = _root;
    if (root == null || _path.isEmpty) return;
    final request = ++_request;
    setState(() {
      _loading = !quiet;
      _failed = false;
    });
    var entries = const <SafEntryDto>[];
    var failed = false;
    try {
      entries = await ref
          .read(systemPlatformServiceProvider)
          .listSafDirectory(treeUri: root.uri, parentDocumentUri: _path.last.uri);
    } catch (_) {
      failed = true;
    }
    if (!mounted || request != _request) return;
    setState(() {
      _entries = entries;
      _failed = failed;
      _loading = false;
    });
  }

  /// Reports what happened, then brings this list and the library up to date.
  Future<void> _finish(String message) async {
    if (!mounted) return;
    showMessage(context, message);
    await _load(quiet: true);
    if (mounted) unawaited(ref.read(mediaSyncProvider.notifier).startIncrementalScan());
  }

  Future<void> _createFolder() async {
    final root = _root;
    if (root == null || _path.isEmpty) return;
    final parent = _path.last.uri ?? root.uri;
    final name = await promptForName(
      context,
      title: 'New folder',
      label: 'Name',
      actionLabel: 'Create',
    );
    if (name == null || !mounted) return;
    final created = await ref
        .read(systemPlatformServiceProvider)
        .createSafFolder(parentDocumentUri: parent, name: name);
    await _finish(created != null ? 'Created $name' : "Couldn't create the folder here.");
  }

  Future<void> _copyOrMove(SafEntryDto entry, {required bool move}) async {
    final platform = ref.read(systemPlatformServiceProvider);
    final folders = await ref.read(safFoldersProvider.future);
    if (!mounted) return;
    final writable = folders.where((f) => f.canWrite).toList(growable: false);
    final destination = await showAppSheet<SafFolderDto>(
      context,
      title: move ? 'Move to' : 'Copy to',
      subtitle: entry.name,
      children: (context) => [
        for (final f in writable)
          AppRow(
            icon: Icons.folder_rounded,
            iconColor: context.surfaces.folder,
            title: f.displayName,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 8),
            onTap: () => Navigator.of(context).pop(f),
          ),
      ],
    );
    if (destination == null || !mounted) return;
    showMessage(context, move ? 'Moving ${entry.name}' : 'Copying ${entry.name}');
    final result = move
        ? await platform.moveSafDocument(
            sourceUri: entry.uri,
            destinationFolderUri: destination.uri,
            displayName: entry.name,
            mimeType: entry.mimeType,
          )
        : await platform.copySafDocument(
            sourceUri: entry.uri,
            destinationFolderUri: destination.uri,
            displayName: entry.name,
            mimeType: entry.mimeType,
          );
    await _finish(
      result != null
          ? '${move ? 'Moved' : 'Copied'} to ${destination.displayName}'
          : "Couldn't ${move ? 'move' : 'copy'} it. The original is unchanged.",
    );
  }

  Future<void> _rename(SafEntryDto entry) async {
    final name = await promptForName(
      context,
      title: 'Rename',
      label: 'Name',
      actionLabel: 'Rename',
      initial: entry.name,
    );
    if (name == null || name == entry.name || !mounted) return;
    final renamed = await ref
        .read(systemPlatformServiceProvider)
        .renameSafDocument(documentUri: entry.uri, newName: name);
    await _finish(renamed != null ? 'Renamed to $name' : "Couldn't rename ${entry.name}.");
  }

  Future<void> _delete(SafEntryDto entry) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete ${entry.name}?',
      message: entry.isDirectory
          ? 'The folder and everything in it are removed from your phone for good.'
          : 'This removes it from your phone for good.',
      actionLabel: 'Delete',
    );
    if (!confirmed || !mounted) return;
    final deleted = await ref.read(systemPlatformServiceProvider).deleteSafDocument(entry.uri);
    await _finish(deleted ? 'Deleted ${entry.name}' : "Couldn't delete ${entry.name}.");
  }

  Future<void> _removeRoot(SafFolderDto root) async {
    final confirmed = await confirmAction(
      context,
      title: 'Remove ${root.displayName} from this list?',
      message: 'The folder and its files stay on your phone. You can add it again later.',
      actionLabel: 'Remove',
      isDestructive: false,
    );
    if (!confirmed || !mounted) return;
    await ref.read(systemPlatformServiceProvider).revokeSafFolder(root.uri);
    ref.invalidate(safFoldersProvider);
    if (mounted) showMessage(context, 'Removed ${root.displayName}');
  }

  void _openFile(SafEntryDto entry) => unawaited(
        openMedia(
          context,
          ref,
          contentUri: entry.uri,
          mimeType: entry.mimeType,
          title: entry.name,
        ),
      );

  void _showEntryActions(SafEntryDto entry) {
    final canWrite = _root?.canWrite ?? false;
    unawaited(
      showActionSheet(
        context,
        title: entry.name,
        subtitle: entry.isDirectory ? 'Folder' : AppFormatters.formatBytes(entry.sizeBytes),
        actions: [
          SheetAction(
            icon: entry.isDirectory ? Icons.folder_open_rounded : Icons.open_in_new_rounded,
            label: 'Open',
            onTap: () =>
                entry.isDirectory ? unawaited(_openFolder(entry)) : _openFile(entry),
          ),
          if (!entry.isDirectory)
            SheetAction(
              icon: Icons.share_outlined,
              label: 'Share',
              onTap: () => unawaited(
                shareMedia(context, ref, uris: [entry.uri], mimeType: entry.mimeType),
              ),
            ),
          if (canWrite) ...[
            if (!entry.isDirectory) ...[
              SheetAction(
                icon: Icons.copy_rounded,
                label: 'Copy to',
                onTap: () => unawaited(_copyOrMove(entry, move: false)),
              ),
              SheetAction(
                icon: Icons.drive_file_move_outlined,
                label: 'Move to',
                onTap: () => unawaited(_copyOrMove(entry, move: true)),
              ),
            ],
            SheetAction(
              icon: Icons.edit_outlined,
              label: 'Rename',
              onTap: () => unawaited(_rename(entry)),
            ),
            SheetAction(
              icon: Icons.delete_outline_rounded,
              label: 'Delete',
              isDestructive: true,
              onTap: () => unawaited(_delete(entry)),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _hideFolder(MediaFolderRow folder) async {
    final dao = ref.read(mediaLibraryDaoProvider);
    await dao.setFolderExcluded(folder.id, true);
    if (!mounted) return;
    showMessage(
      context,
      '${folder.displayName} is hidden from your library',
      actionLabel: 'Undo',
      onAction: () => unawaited(dao.setFolderExcluded(folder.id, false)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final root = _root;
    return PopScope<void>(
      canPop: root == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goUp();
      },
      child: AppPage(
        title: root == null ? 'Browse' : _path.last.name,
        subtitle: _path.length > 1
            ? 'In ${_path.take(_path.length - 1).map((p) => p.name).join(' / ')}'
            : null,
        onBack: root == null ? null : _goUp,
        scrollKey: PageStorageKey<String>('browse-${root?.uri}-${_path.lastOrNull?.uri}'),
        actions: [
          if (root == null)
            RoundIconButton(
              icon: Icons.add_rounded,
              tooltip: 'Add folder',
              onPressed: () => unawaited(_addFolder()),
            )
          else if (root.canWrite)
            RoundIconButton(
              icon: Icons.create_new_folder_outlined,
              tooltip: 'New folder',
              onPressed: () => unawaited(_createFolder()),
            ),
        ],
        slivers: (context, layout) => root == null ? _start(layout) : [_folder(layout)],
      ),
    );
  }

  List<Widget> _start(PageLayout layout) {
    final surfaces = context.surfaces;
    final folders = ref.watch(foldersByTypeProvider(null)).asData?.value;
    final visible = folders?.where((f) => !f.isExcluded).toList(growable: false);
    final hiddenCount = (folders?.length ?? 0) - (visible?.length ?? 0);
    return [
      layout.box(
        AppGroup(
          title: 'Your folders',
          footer: 'Add a folder from the phone or an SD card to open, copy, move, rename and '
              'delete the files in it.',
          children: [
            ...ref.watch(safFoldersProvider).when(
                  loading: () => const [
                    Padding(padding: AppSpacing.cardPadding, child: AppSkeletonBox(height: 34)),
                  ],
                  error: (_, _) => [
                    AppRow(
                      title: "Your folders didn't load",
                      icon: Icons.error_outline_rounded,
                      iconColor: surfaces.error,
                      trailing: TextButton(
                        onPressed: () => ref.invalidate(safFoldersProvider),
                        child: const Text('Try again'),
                      ),
                    ),
                  ],
                  data: (roots) => [
                    for (final f in roots)
                      AppRow(
                        icon: Icons.folder_special_rounded,
                        iconColor: surfaces.folder,
                        title: f.displayName,
                        subtitle: f.canWrite ? null : 'View only',
                        trailing: IconButton(
                          tooltip: 'Remove from this list',
                          onPressed: () => unawaited(_removeRoot(f)),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: surfaces.textSecondary,
                          ),
                        ),
                        onTap: () => unawaited(_openRoot(f)),
                      ),
                  ],
                ),
            AppRow(
              icon: Icons.add_rounded,
              iconColor: surfaces.accent,
              title: 'Add folder',
              titleColor: surfaces.accent,
              onTap: () => unawaited(_addFolder()),
            ),
          ],
        ),
        bottom: AppSpacing.md,
      ),
      if (visible != null && visible.isNotEmpty) ...[
        layout.box(
          SectionHeader(
            title: 'Media folders',
            actionLabel: hiddenCount > 0 ? '$hiddenCount hidden' : null,
            onAction: () => unawaited(context.push(AppRoutes.settingsLibrary)),
          ),
        ),
        AdaptiveRows(
          layout: layout,
          itemCount: visible.length,
          itemBuilder: (context, i) {
            final f = visible[i];
            void open() => unawaited(
                  openLibraryFolder(context, ref, folderId: f.id, name: f.displayName),
                );
            return AppRow(
              rounded: true,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 8),
              icon: Icons.folder_rounded,
              iconColor: surfaces.folder,
              title: f.displayName,
              subtitle: AppFormatters.count(f.itemCount, 'item'),
              subtitleLines: 1,
              trailing: MoreButton(
                onPressed: () => unawaited(
                  showActionSheet(
                    context,
                    title: f.displayName,
                    subtitle: f.relativePath,
                    actions: [
                      SheetAction(
                        icon: Icons.folder_open_rounded,
                        label: 'Open',
                        onTap: open,
                      ),
                      SheetAction(
                        icon: Icons.visibility_off_outlined,
                        label: 'Hide from library',
                        onTap: () => unawaited(_hideFolder(f)),
                      ),
                    ],
                  ),
                ),
              ),
              onTap: open,
            );
          },
        ),
      ],
    ];
  }

  Widget _folder(PageLayout layout) {
    if (_loading) return layout.box(const LoadingSkeleton());
    if (_failed) {
      return PageMessage(
        child: AppEmptyState(
          icon: Icons.folder_off_outlined,
          accentColor: context.surfaces.error,
          title: "This folder won't open",
          description: 'It may have been moved or deleted, or the SD card was taken out.',
          actionLabel: 'Try again',
          onAction: () => unawaited(_load()),
          secondaryLabel: 'Go back',
          onSecondaryAction: _goUp,
        ),
      );
    }
    if (_entries.isEmpty) {
      final canWrite = _root?.canWrite ?? false;
      return PageMessage(
        child: AppEmptyState(
          icon: Icons.folder_open_rounded,
          accentColor: context.surfaces.folder,
          title: 'This folder is empty',
          description: canWrite
              ? 'Copy or move files here, or start with a new folder.'
              : 'Files added to it show up here.',
          actionLabel: canWrite ? 'New folder' : null,
          onAction: () => unawaited(_createFolder()),
        ),
      );
    }
    return AdaptiveRows(
      layout: layout,
      itemCount: _entries.length,
      itemBuilder: (context, i) {
        final e = _entries[i];
        final surfaces = context.surfaces;
        final (icon, color) = switch (e.mimeType.split('/').first) {
          _ when e.isDirectory => (Icons.folder_rounded, surfaces.folder),
          'video' => (Icons.play_arrow_rounded, surfaces.video),
          'audio' => (Icons.music_note_rounded, surfaces.music),
          'image' => (Icons.photo_rounded, surfaces.photo),
          _ => (Icons.insert_drive_file_outlined, surfaces.textSecondary),
        };
        return AppRow(
          rounded: true,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 8),
          icon: icon,
          iconColor: color,
          title: e.name,
          subtitle: e.isDirectory ? null : AppFormatters.formatBytes(e.sizeBytes),
          subtitleLines: 1,
          trailing: MoreButton(onPressed: () => _showEntryActions(e)),
          onTap: () => e.isDirectory ? unawaited(_openFolder(e)) : _openFile(e),
          onLongPress: () => _showEntryActions(e),
        );
      },
    );
  }
}
