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
import '../../../shared/widgets/media_card.dart';
import '../../../shared/widgets/media_hub_logo.dart';
import '../../../shared/widgets/search_field.dart';
import '../../../shared/widgets/sort_bottom_sheet.dart';

/// File Browser shell supporting internal storage / SAF roots, breadcrumbs,
/// sorting, search, grid/list toggle, and honest operation badges (Phase 4).
class BrowseScreen extends ConsumerStatefulWidget {
  const BrowseScreen({super.key});

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isGridView = false;
  SortConfig<BrowseSortField> _sort = const SortConfig(field: BrowseSortField.name);
  final List<String> _breadcrumbs = <String>['Internal Storage'];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showPhaseNote(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _showFolderActions(FolderEntry folder) {
    MediaActionSheet.show(
      context,
      title: folder.name,
      subtitle: folder.pathLabel,
      actions: [
        MediaActionItem(
          icon: Icons.folder_open_rounded,
          label: 'Open',
          onTap: () => setState(() => _breadcrumbs.add(folder.name)),
        ),
        const MediaActionItem(
          icon: Icons.drive_file_rename_outline_rounded,
          label: 'Rename',
          trailingBadge: 'Phase 4',
        ),
        const MediaActionItem(
          icon: Icons.copy_rounded,
          label: 'Copy',
          trailingBadge: 'Phase 4',
        ),
        const MediaActionItem(
          icon: Icons.drive_file_move_outlined,
          label: 'Move',
          trailingBadge: 'Phase 4',
        ),
        const MediaActionItem(
          icon: Icons.share_outlined,
          label: 'Share',
          trailingBadge: 'Phase 6',
        ),
        const MediaActionItem(
          icon: Icons.delete_outline_rounded,
          label: 'Delete',
          isDestructive: true,
          trailingBadge: 'Phase 4',
        ),
        MediaActionItem(
          icon: Icons.info_outline_rounded,
          label: 'Properties',
          onTap: () => _showPhaseNote(
            '${folder.name} · ${folder.itemCount} items · '
            '${AppFormatters.formatBytes(folder.totalBytes)}',
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;
    final previewEnabled = ref.watch(previewDataEnabledProvider);
    final foldersAsync = ref.watch(allFoldersProvider);

    return Scaffold(
      body: Column(
        children: [
          AppHeader(
            title: 'Browse',
            subtitle: 'Internal storage & SAF directories',
            actions: [
              IconButton(
                tooltip: _isGridView ? 'Switch to list' : 'Switch to grid',
                icon: Icon(
                  _isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
                  color: surfaces.textPrimary,
                ),
                onPressed: () => setState(() => _isGridView = !_isGridView),
              ),
              IconButton(
                tooltip: 'Sort folders',
                icon: Icon(Icons.sort_rounded, color: surfaces.textPrimary),
                onPressed: () => SortBottomSheet.show<BrowseSortField>(
                  context,
                  title: 'Sort items',
                  options: BrowseSortField.values,
                  labelBuilder: (f) => switch (f) {
                    BrowseSortField.name => 'Name',
                    BrowseSortField.dateModified => 'Date modified',
                    BrowseSortField.size => 'Size',
                    BrowseSortField.itemCount => 'Item count',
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

          // Storage root cards (honest Phase 4 status)
          SizedBox(
            height: 76,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              scrollDirection: Axis.horizontal,
              children: [
                _RootChipCard(
                  icon: Icons.smartphone_rounded,
                  title: 'Internal Storage',
                  subtitle: 'SAF / MediaStore',
                  active: true,
                  onTap: () => setState(() {
                    _breadcrumbs
                      ..clear()
                      ..add('Internal Storage');
                  }),
                ),
                const SizedBox(width: AppSpacing.xs),
                _RootChipCard(
                  icon: Icons.folder_special_outlined,
                  title: 'Selected Folders',
                  subtitle: 'SAF picker (Phase 4)',
                  active: false,
                  onTap: () => _showPhaseNote(
                    'Storage Access Framework folder picker is wired in Phase 4.',
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                _RootChipCard(
                  icon: Icons.sd_card_outlined,
                  title: 'SD Card',
                  subtitle: 'Detected in Phase 4',
                  active: false,
                  onTap: () => _showPhaseNote(
                    'Removable SD card detection uses StorageManager in Phase 4.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Breadcrumbs
          SizedBox(
            height: 30,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              scrollDirection: Axis.horizontal,
              itemCount: _breadcrumbs.length,
              separatorBuilder: (_, _) =>
                  Icon(Icons.chevron_right_rounded, size: 16, color: surfaces.textTertiary),
              itemBuilder: (_, index) {
                final isLast = index == _breadcrumbs.length - 1;
                return InkWell(
                  borderRadius: AppSpacing.borderRadiusSm,
                  onTap: isLast
                      ? null
                      : () => setState(
                            () => _breadcrumbs.removeRange(index + 1, _breadcrumbs.length),
                          ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        _breadcrumbs[index],
                        style: textTheme.labelMedium!.copyWith(
                          color: isLast ? surfaces.accent : surfaces.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
            child: SearchField(
              controller: _searchController,
              hintText: 'Search folders…',
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: foldersAsync.when(
              data: (folders) {
                if (folders.isEmpty) {
                  return AppEmptyState(
                    icon: Icons.folder_outlined,
                    title: 'No Directories Linked Yet',
                    description:
                        'File browsing, SAF tree permissions, and real file mutations '
                        '(rename, copy, move, delete) are scheduled for Phase 4. '
                        'Nothing is simulated as modifying your storage.',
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
                final list = folders.where((f) {
                  if (q.isEmpty) return true;
                  return f.name.toLowerCase().contains(q) ||
                      f.pathLabel.toLowerCase().contains(q);
                }).toList();

                list.sort((a, b) {
                  final cmp = switch (_sort.field) {
                    BrowseSortField.name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                    BrowseSortField.dateModified => a.modifiedAt.compareTo(b.modifiedAt),
                    BrowseSortField.size => a.totalBytes.compareTo(b.totalBytes),
                    BrowseSortField.itemCount => a.itemCount.compareTo(b.itemCount),
                  };
                  return _sort.ascending ? cmp : -cmp;
                });

                if (_breadcrumbs.length > 1) {
                  return AppEmptyState(
                    icon: Icons.folder_open_rounded,
                    title: _breadcrumbs.last,
                    description:
                        'Preview folder hierarchy only. Actual file listings and '
                        'rename/copy/move/delete operations arrive in Phase 4.',
                    actionLabel: 'Back to root',
                    onAction: () => setState(() {
                      _breadcrumbs
                        ..clear()
                        ..add('Internal Storage');
                    }),
                  );
                }

                if (_isGridView) {
                  return LayoutBuilder(
                    builder: (_, constraints) {
                      final cols = constraints.maxWidth >= 600 ? 4 : 2;
                      return GridView.builder(
                        key: const PageStorageKey<String>('browse-grid'),
                        padding: AppSpacing.screenPadding,
                        itemCount: list.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: AppSpacing.sm,
                          crossAxisSpacing: AppSpacing.sm,
                          childAspectRatio: 1.25,
                        ),
                        itemBuilder: (_, i) => FolderTile(
                          folder: list[i],
                          isGrid: true,
                          onTap: () => setState(() => _breadcrumbs.add(list[i].name)),
                          onMoreTap: () => _showFolderActions(list[i]),
                        ),
                      );
                    },
                  );
                }

                return ListView.separated(
                  key: const PageStorageKey<String>('browse-list'),
                  padding: AppSpacing.screenPadding,
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xxs),
                  itemBuilder: (_, i) => FolderTile(
                    folder: list[i],
                    onTap: () => setState(() => _breadcrumbs.add(list[i].name)),
                    onMoreTap: () => _showFolderActions(list[i]),
                  ),
                );
              },
              loading: () => const LoadingSkeleton(itemCount: 4),
              error: (err, _) => AppEmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Browse Error',
                description: '$err',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RootChipCard extends StatelessWidget {
  const _RootChipCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return SizedBox(
      width: 176,
      child: MediaCard(
        selected: active,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
        child: Row(
          children: [
            Icon(icon, size: 22, color: active ? surfaces.accent : surfaces.textSecondary),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.labelLarge!.copyWith(
                          color: surfaces.textPrimary,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
