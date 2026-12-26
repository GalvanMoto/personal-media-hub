import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/formatters.dart';
import '../models/media_models.dart';
import 'media_card.dart';
import 'media_hub_logo.dart';

/// Square artwork card for Music albums.
class AlbumCard extends StatelessWidget {
  const AlbumCard({
    required this.album,
    this.onTap,
    this.width = 148,
    this.animationsEnabled = true,
    super.key,
  });

  final AlbumEntry album;
  final VoidCallback? onTap;
  final double width;
  final bool animationsEnabled;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;

    return SizedBox(
      width: width,
      child: MediaCard(
        onTap: onTap,
        animationsEnabled: animationsEnabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: ArtworkSurface(
                tone: album.artwork,
                borderRadius: BorderRadius.zero,
                iconSize: 32,
                showPreviewTag: album.isPreview,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xs + 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.title,
                    style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${album.artist} · ${album.year}',
                    style: textTheme.bodySmall,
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

/// Circular monogram card for Music artists.
class ArtistCard extends StatelessWidget {
  const ArtistCard({
    required this.artist,
    this.onTap,
    this.width = 112,
    this.animationsEnabled = true,
    super.key,
  });

  final ArtistEntry artist;
  final VoidCallback? onTap;
  final double width;
  final bool animationsEnabled;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;

    return SizedBox(
      width: width,
      child: MediaCard(
        onTap: onTap,
        animationsEnabled: animationsEnabled,
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: artist.accentColor.withValues(alpha: 0.16),
                border: Border.all(color: artist.accentColor.withValues(alpha: 0.45)),
              ),
              alignment: Alignment.center,
              child: Text(
                AppFormatters.initials(artist.name),
                style: textTheme.titleMedium!.copyWith(color: artist.accentColor),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              artist.name,
              style: textTheme.labelLarge!.copyWith(color: surfaces.textPrimary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            Text(
              '${artist.trackCount} tracks',
              style: textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Crisp list row for audio tracks with lossless codec badge and active state.
class SongTile extends StatelessWidget {
  const SongTile({
    required this.track,
    this.isCurrent = false,
    this.isPlaying = false,
    this.onTap,
    this.onMoreTap,
    super.key,
  });

  final AudioEntry track;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback? onTap;
  final VoidCallback? onMoreTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;

    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.borderRadiusMd,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              height: 48,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'artwork-${track.id}',
                    child: ArtworkSurface(
                      tone: track.artwork,
                      borderRadius: AppSpacing.borderRadiusSm,
                      iconSize: 20,
                    ),
                  ),
                  if (isCurrent)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.48),
                        borderRadius: AppSpacing.borderRadiusSm,
                      ),
                      child: Icon(
                        isPlaying ? Icons.equalizer_rounded : Icons.pause_rounded,
                        size: 20,
                        color: surfaces.accent,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    track.title,
                    style: textTheme.titleSmall!.copyWith(
                      color: isCurrent ? surfaces.accent : surfaces.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${track.artist} · ${track.album}',
                          style: textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (track.isLossless) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: surfaces.secondaryContainer,
                            borderRadius: AppSpacing.borderRadiusXs,
                          ),
                          child: Text(
                            track.codec,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: surfaces.secondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              AppFormatters.formatDuration(track.duration),
              style: textTheme.bodySmall,
            ),
            if (onMoreTap != null)
              IconButton(
                onPressed: onMoreTap,
                tooltip: 'More options',
                icon: Icon(Icons.more_vert_rounded, size: 18, color: surfaces.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}
