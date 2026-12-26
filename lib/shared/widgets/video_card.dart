import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/formatters.dart';
import '../models/media_models.dart';
import 'media_card.dart';
import 'media_hub_logo.dart';

/// Video presentation card supporting both 16:9 grid/carousel and compact list layouts,
/// plus multi-select overlay, duration pill, resolution/HDR tags, and resume progress.
class VideoCard extends StatelessWidget {
  const VideoCard({
    required this.video,
    this.isList = false,
    this.selected = false,
    this.selectionMode = false,
    this.showResumeBadge = false,
    this.onTap,
    this.onLongPress,
    this.onMoreTap,
    this.animationsEnabled = true,
    super.key,
  });

  final VideoEntry video;
  final bool isList;
  final bool selected;
  final bool selectionMode;
  final bool showResumeBadge;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onMoreTap;
  final bool animationsEnabled;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;

    final thumbnail = AspectRatio(
      aspectRatio: 16 / 9,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ArtworkSurface(
            tone: video.artwork,
            borderRadius: BorderRadius.zero,
            iconSize: isList ? 22 : 28,
            showPreviewTag: video.isPreview,
          ),
          if (video.resolution != null || video.hdrTag != null)
            Positioned(
              top: 6,
              right: 6,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (video.hdrTag != null) ...[
                    _MediaPill(label: video.hdrTag!, highlight: true),
                    const SizedBox(width: 4),
                  ],
                  if (video.resolution != null) _MediaPill(label: video.resolution!),
                ],
              ),
            ),
          Positioned(
            bottom: 6,
            right: 6,
            child: _MediaPill(label: AppFormatters.formatDuration(video.duration)),
          ),
          if (showResumeBadge && video.hasResumeProgress)
            const Positioned(
              bottom: 6,
              left: 6,
              child: _MediaPill(label: 'Resume', highlight: true),
            ),
          if (video.progress > 0.01)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LinearProgressIndicator(
                value: video.progress.clamp(0.0, 1.0),
                minHeight: 3,
                backgroundColor: Colors.black.withValues(alpha: 0.45),
                valueColor: AlwaysStoppedAnimation<Color>(surfaces.accent),
              ),
            ),
          if (selectionMode || selected)
            Positioned(
              top: 6,
              left: 6,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: selected ? surfaces.accent : Colors.black.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? surfaces.accent : Colors.white70,
                    width: 1.5,
                  ),
                ),
                child: selected
                    ? Icon(Icons.check_rounded, size: 14, color: surfaces.onAccent)
                    : null,
              ),
            ),
        ],
      ),
    );

    if (isList) {
      return MediaCard(
        selected: selected,
        onTap: onTap,
        onLongPress: onLongPress,
        animationsEnabled: animationsEnabled,
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Row(
          children: [
            SizedBox(
              width: 128,
              child: ClipRRect(
                borderRadius: AppSpacing.borderRadiusSm,
                child: thumbnail,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    video.title,
                    style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${video.folderName} · ${video.extension} · '
                    '${AppFormatters.formatBytes(video.sizeBytes)}',
                    style: textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (video.isFavorite)
              Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Icon(Icons.favorite_rounded, size: 16, color: surfaces.secondary),
              ),
            if (onMoreTap != null && !selectionMode)
              IconButton(
                onPressed: onMoreTap,
                tooltip: 'More options',
                icon: Icon(Icons.more_vert_rounded, size: 18, color: surfaces.textSecondary),
              ),
          ],
        ),
      );
    }

    return MediaCard(
      selected: selected,
      onTap: onTap,
      onLongPress: onLongPress,
      animationsEnabled: animationsEnabled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          thumbnail,
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.sm,
              AppSpacing.xs,
              AppSpacing.xxs,
              AppSpacing.xs,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        video.title,
                        style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${video.folderName} · ${AppFormatters.formatBytes(video.sizeBytes)}',
                        style: textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (onMoreTap != null && !selectionMode)
                  SizedBox(
                    width: 36,
                    height: 36,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      onPressed: onMoreTap,
                      tooltip: 'More options',
                      icon: Icon(Icons.more_vert_rounded, size: 18, color: surfaces.textSecondary),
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

class _MediaPill extends StatelessWidget {
  const _MediaPill({required this.label, this.highlight = false});

  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: highlight
            ? surfaces.accent.withValues(alpha: 0.9)
            : Colors.black.withValues(alpha: 0.68),
        borderRadius: AppSpacing.borderRadiusXs,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          color: highlight ? surfaces.onAccent : Colors.white,
        ),
      ),
    );
  }
}
