import 'package:flutter/material.dart';

import '../../core/database/converters.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/formatters.dart';
import '../models/media_models.dart';

/// Clean folder row/tile used across Video Folders, Photo Albums, and Browse File Manager.
class FolderTile extends StatelessWidget {
  const FolderTile({
    required this.folder,
    this.isGrid = false,
    this.onTap,
    this.onMoreTap,
    super.key,
  });

  final FolderEntry folder;
  final bool isGrid;
  final VoidCallback? onTap;
  final VoidCallback? onMoreTap;

  IconData _resolveIcon() {
    if (folder.source == StorageSource.saf) return Icons.drive_file_move_outlined;
    return switch (folder.mediaType) {
      MediaType.video => Icons.video_library_outlined,
      MediaType.audio => Icons.library_music_outlined,
      MediaType.image => Icons.photo_album_outlined,
      null => Icons.folder_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;

    if (isGrid) {
      return Material(
        color: surfaces.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusLg,
          side: BorderSide(color: surfaces.borderSubtle),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: AppSpacing.borderRadiusLg,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: surfaces.accentContainer,
                        borderRadius: AppSpacing.borderRadiusSm,
                      ),
                      child: Icon(_resolveIcon(), size: 20, color: surfaces.accent),
                    ),
                    const Spacer(),
                    if (onMoreTap != null)
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        onPressed: onMoreTap,
                        tooltip: 'Folder options',
                        icon: Icon(Icons.more_vert_rounded, size: 18, color: surfaces.textSecondary),
                      ),
                  ],
                ),
                const Spacer(),
                Text(
                  folder.name,
                  style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${folder.itemCount} items · ${AppFormatters.formatBytes(folder.totalBytes)}',
                  style: textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.borderRadiusMd,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs + 2,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: surfaces.accentContainer,
                borderRadius: AppSpacing.borderRadiusMd,
              ),
              child: Icon(_resolveIcon(), size: 22, color: surfaces.accent),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    folder.name,
                    style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${folder.pathLabel} · ${folder.itemCount} items · '
                    '${AppFormatters.formatBytes(folder.totalBytes)}',
                    style: textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (onMoreTap != null)
              IconButton(
                onPressed: onMoreTap,
                tooltip: 'Folder options',
                icon: Icon(Icons.more_vert_rounded, size: 18, color: surfaces.textSecondary),
              )
            else
              Icon(Icons.chevron_right_rounded, size: 20, color: surfaces.textTertiary),
          ],
        ),
      ),
    );
  }
}
