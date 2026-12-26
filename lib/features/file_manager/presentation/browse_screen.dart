import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/widgets/action_sheets.dart';
import '../../../shared/widgets/app_bottom_navigation.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/media_card.dart';

/// Real File Manager powered by Android Storage Access Framework (SAF) + MediaStore folders.
/// Every action mutates actual documents through Android-supported ContentResolver APIs.
class BrowseScreen extends ConsumerStatefulWidget {
  const BrowseScreen({super.key});

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  SafFolderDto? _activeTree;
  final List<({String name, String? docUri})> _stack = <({String name, String? docUri})>[];
  List<SafEntryDto> _entries = const <SafEntryDto>[];
  bool _loading = false;
  String? _error;

  Future<void> _addSafFolder() async {
    final picked = await ref.read(systemPlatformServiceProvider).pickSafFolder();
    if (picked == null) return;
    ref.invalidate(safFoldersProvider);
    await _openTree(picked);
  }

  Future<void> _openTree(SafFolderDto tree) async {
    setState(() {
      _activeTree = tree;
      _stack
        ..clear()
        ..add((name: tree.displayName, docUri: null));
    });
    await _loadCurrentDirectory();
  }

  Future<void> _loadCurrentDirectory() async {
    final tree = _activeTree;
    if (tree == null || _stack.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(systemPlatformServiceProvider).listSafDirectory(
            treeUri: tree.uri,
            parentDocumentUri: _stack.last.docUri,
          );
      if (mounted) {
        setState(() {
          _entries = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _createFolder() async {
    final tree = _activeTree;
    if (tree == null || _stack.isEmpty) return;
    final parentUri = _stack.last.docUri ?? tree.uri;
    final name = await _promptText('Create Folder', 'Folder name');
    if (name == null || name.isEmpty) return;
    final created = await ref.read(systemPlatformServiceProvider).createSafFolder(
          parentDocumentUri: parentUri,
          name: name,
        );
    _snack(created != null ? 'Folder "$name" created.' : 'Unable to create folder (read-only?).');
    await _loadCurrentDirectory();
  }

  Future<void> _copyOrMoveEntry(SafEntryDto entry, {required bool move}) async {
    final folders = await ref.read(safFoldersProvider.future);
    final writable = folders.where((f) => f.canWrite).toList(growable: false);
    if (!mounted) return;
    if (writable.isEmpty) {
      _snack('Grant a writable SAF folder first to ${move ? 'move' : 'copy'} files.');
      return;
    }

    final dest = await showModalBottomSheet<SafFolderDto>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${move ? 'Move' : 'Copy'} "${entry.name}" to…',
                style: Theme.of(ctx).textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.xs),
              ...writable.map(
                (f) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.folder_outlined, color: ctx.surfaces.accent),
                  title: Text(f.displayName),
                  subtitle: const Text('Root directory'),
                  onTap: () => Navigator.of(ctx).pop(f),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (dest == null || !mounted) return;

    final service = ref.read(systemPlatformServiceProvider);
    final result = move
        ? await service.moveSafDocument(
            sourceUri: entry.uri,
            destinationFolderUri: dest.uri,
            displayName: entry.name,
            mimeType: entry.mimeType,
          )
        : await service.copySafDocument(
            sourceUri: entry.uri,
            destinationFolderUri: dest.uri,
            displayName: entry.name,
            mimeType: entry.mimeType,
          );
    _snack(
      result != null
          ? '${move ? 'Moved' : 'Copied'} "${entry.name}" to "${dest.displayName}".'
          : '${move ? 'Move' : 'Copy'} failed — original file kept intact.',
    );
    await _loadCurrentDirectory();
    unawaited(ref.read(mediaSyncProvider.notifier).startIncrementalScan());
  }

  Future<void> _renameEntry(SafEntryDto entry) async {
    final nextName = await _promptText('Rename', entry.name, initial: entry.name);
    if (nextName == null || nextName.isEmpty || nextName == entry.name) return;
    final renamed = await ref.read(systemPlatformServiceProvider).renameSafDocument(
          documentUri: entry.uri,
          newName: nextName,
        );
    _snack(renamed != null ? 'Renamed to "$nextName".' : 'Rename failed.');
    await _loadCurrentDirectory();
    unawaited(ref.read(mediaSyncProvider.notifier).startIncrementalScan());
  }

  Future<void> _deleteEntry(SafEntryDto entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${entry.name}"?'),
        content: const Text('This permanently removes the file/folder via Android SAF.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await ref.read(systemPlatformServiceProvider).deleteSafDocument(entry.uri);
    _snack(ok ? 'Deleted "${entry.name}".' : 'Delete failed.');
    await _loadCurrentDirectory();
    unawaited(ref.read(mediaSyncProvider.notifier).startIncrementalScan());
  }

  Future<String?> _promptText(String title, String hint, {String initial = ''}) async {
    final ctrl = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: ctrl, autofocus: true, decoration: InputDecoration(hintText: hint)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    return result;
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _showEntryActions(SafEntryDto entry) {
    RealActionSheet.show(
      context,
      title: entry.name,
      subtitle: entry.isDirectory
          ? 'Directory'
          : '${entry.mimeType} · ${AppFormatters.formatBytes(entry.sizeBytes)}',
      actions: [
        if (entry.isDirectory)
          RealActionItem(
            icon: Icons.folder_open_rounded,
            label: 'Open folder',
            onTap: () {
              setState(() => _stack.add((name: entry.name, docUri: entry.uri)));
              unawaited(_loadCurrentDirectory());
            },
          )
        else
          RealActionItem(
            icon: Icons.open_in_new_rounded,
            label: 'Open with',
            onTap: () => unawaited(
              ref.read(systemPlatformServiceProvider).openWithSystem(
                    contentUri: entry.uri,
                    mimeType: entry.mimeType,
                  ),
            ),
          ),
        if (!entry.isDirectory)
          RealActionItem(
            icon: Icons.share_outlined,
            label: 'Share',
            onTap: () => unawaited(
              ref.read(systemPlatformServiceProvider).shareContentUris(
                    uris: [entry.uri],
                    mimeType: entry.mimeType,
                    title: entry.name,
                  ),
            ),
          ),
        if (_activeTree?.canWrite == true) ...[
          if (!entry.isDirectory) ...[
            RealActionItem(
              icon: Icons.file_copy_outlined,
              label: 'Copy to SAF folder…',
              onTap: () => unawaited(_copyOrMoveEntry(entry, move: false)),
            ),
            RealActionItem(
              icon: Icons.drive_file_move_outlined,
              label: 'Move to SAF folder…',
              onTap: () => unawaited(_copyOrMoveEntry(entry, move: true)),
            ),
          ],
          RealActionItem(
            icon: Icons.drive_file_rename_outline_rounded,
            label: 'Rename',
            onTap: () => unawaited(_renameEntry(entry)),
          ),
          RealActionItem(
            icon: Icons.delete_outline_rounded,
            label: 'Delete',
            isDestructive: true,
            onTap: () => unawaited(_deleteEntry(entry)),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final grantedAsync = ref.watch(safFoldersProvider);
    final mediaFoldersAsync = ref.watch(foldersByTypeProvider(null));

    return Scaffold(
      body: Column(
        children: [
          AppHeader(
            title: 'Browse',
            subtitle: _activeTree != null ? _activeTree!.displayName : 'Storage Access Framework & MediaStore',
            actions: [
              if (_activeTree != null && _activeTree!.canWrite)
                IconButton(
                  tooltip: 'Create folder',
                  icon: Icon(Icons.create_new_folder_outlined, color: surfaces.textPrimary),
                  onPressed: () => unawaited(_createFolder()),
                ),
              IconButton(
                tooltip: 'Add folder via SAF',
                icon: Icon(Icons.add_rounded, color: surfaces.textPrimary),
                onPressed: () => unawaited(_addSafFolder()),
              ),
            ],
          ),
          if (_activeTree != null) ...[
            SizedBox(
              height: 36,
              child: ListView(
                padding: AppSpacing.horizontalPadding,
                scrollDirection: Axis.horizontal,
                children: [
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _activeTree = null;
                      _stack.clear();
                      _entries = const <SafEntryDto>[];
                    }),
                    icon: const Icon(Icons.arrow_back_rounded, size: 16),
                    label: const Text('Roots'),
                  ),
                  for (var i = 0; i < _stack.length; i++) ...[
                    const Icon(Icons.chevron_right_rounded, size: 16),
                    TextButton(
                      onPressed: i == _stack.length - 1
                          ? null
                          : () {
                              setState(() => _stack.removeRange(i + 1, _stack.length));
                              unawaited(_loadCurrentDirectory());
                            },
                      child: Text(_stack[i].name),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const LoadingSkeleton(itemCount: 5)
                  : _error != null
                      ? AppEmptyState(icon: Icons.error_outline_rounded, title: 'SAF Error', description: _error!)
                      : _entries.isEmpty
                          ? const AppEmptyState(
                              icon: Icons.folder_open_rounded,
                              title: 'Folder Is Empty',
                              description: 'No accessible files or subfolders inside this directory.',
                            )
                          : ListView.separated(
                              padding: AppSpacing.screenPadding,
                              itemCount: _entries.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 4),
                              itemBuilder: (_, i) {
                                final e = _entries[i];
                                return MediaCard(
                                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                                  onTap: () => e.isDirectory
                                      ? () {
                                          setState(() => _stack.add((name: e.name, docUri: e.uri)));
                                          unawaited(_loadCurrentDirectory());
                                        }()
                                      : _showEntryActions(e),
                                  child: Row(
                                    children: [
                                      Icon(
                                        e.isDirectory ? Icons.folder_rounded : Icons.insert_drive_file_outlined,
                                        color: e.isDirectory ? surfaces.accent : surfaces.textSecondary,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall!.copyWith(color: surfaces.textPrimary)),
                                            Text(
                                              e.isDirectory ? 'Folder' : '${e.mimeType} · ${AppFormatters.formatBytes(e.sizeBytes)}',
                                              style: Theme.of(context).textTheme.bodySmall,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Actions',
                                        icon: Icon(Icons.more_vert_rounded, size: 18, color: surfaces.textSecondary),
                                        onPressed: () => _showEntryActions(e),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
            ),
          ] else
            Expanded(
              child: ListView(
                padding: AppSpacing.screenPadding,
                children: [
                  MediaCard(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('User-Selected SAF Folders', style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Grant access to internal directories or SD card folders using Android\'s official Storage Access Framework. No broad root permissions requested.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppButton(
                          label: 'Add Folder via SAF',
                          icon: Icons.create_new_folder_outlined,
                          variant: AppButtonVariant.tonal,
                          onPressed: () => unawaited(_addSafFolder()),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        grantedAsync.when(
                          data: (folders) {
                            if (folders.isEmpty) {
                              return Text('No SAF folders granted yet.', style: Theme.of(context).textTheme.bodySmall);
                            }
                            return Column(
                              children: folders.map((f) {
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(Icons.folder_special_outlined, color: surfaces.accent),
                                  title: Text(f.displayName),
                                  subtitle: Text(f.canWrite ? 'Read / Write' : 'Read only'),
                                  trailing: IconButton(
                                    tooltip: 'Revoke access',
                                    icon: Icon(Icons.link_off_rounded, color: surfaces.error),
                                    onPressed: () async {
                                      await ref.read(systemPlatformServiceProvider).revokeSafFolder(f.uri);
                                      ref.invalidate(safFoldersProvider);
                                    },
                                  ),
                                  onTap: () => unawaited(_openTree(f)),
                                );
                              }).toList(growable: false),
                            );
                          },
                          loading: () => const AppLoadingIndicator(),
                          error: (e, _) => Text('Error: $e'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text('Indexed MediaStore Folders', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  mediaFoldersAsync.when(
                    data: (folders) {
                      if (folders.isEmpty) {
                        return const MediaCard(
                          padding: AppSpacing.cardPaddingCompact,
                          child: Text('No MediaStore folders indexed yet.'),
                        );
                      }
                      return Column(
                        children: folders.map((f) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: MediaCard(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                              child: Row(
                                children: [
                                  Icon(Icons.folder_outlined, color: surfaces.textSecondary),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(f.displayName, style: Theme.of(context).textTheme.titleSmall!.copyWith(color: surfaces.textPrimary)),
                                        Text(
                                          '${f.itemCount} items · ${f.relativePath ?? f.uri}',
                                          style: Theme.of(context).textTheme.bodySmall,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: !f.isExcluded,
                                    onChanged: (included) => unawaited(
                                      ref.read(mediaLibraryDaoProvider).setFolderExcluded(f.id, !included),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(growable: false),
                      );
                    },
                    loading: () => const LoadingSkeleton(itemCount: 3),
                    error: (e, _) => Text('Error: $e'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
