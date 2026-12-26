import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/formatters.dart';
import '../models/media_models.dart';
import 'media_hub_logo.dart';

/// Persistent mini-player anchored above the bottom navigation bar.
///
/// Reflects shared [PlaybackSessionState] across all tabs. Real audio engine
/// decoding arrives in Phase 3; controls transparently manage UI state only.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({
    required this.session,
    required this.onTogglePlayPause,
    required this.onOpenQueue,
    this.onTap,
    this.onClose,
    this.animationsEnabled = true,
    super.key,
  });

  final PlaybackSessionState session;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onOpenQueue;
  final VoidCallback? onTap;
  final VoidCallback? onClose;
  final bool animationsEnabled;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.effective(
      context,
      AppMotion.medium,
      animationsEnabled: animationsEnabled,
    );

    return AnimatedSwitcher(
      duration: duration,
      transitionBuilder: (child, animation) => SizeTransition(
        sizeFactor: animation,
        alignment: AlignmentDirectional.bottomCenter,
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: session.hasTrack
          ? _MiniPlayerContent(
              key: ValueKey<String>(session.currentTrack!.id),
              session: session,
              onTogglePlayPause: onTogglePlayPause,
              onOpenQueue: onOpenQueue,
              onTap: onTap,
              onClose: onClose,
            )
          : const SizedBox.shrink(),
    );
  }
}

class _MiniPlayerContent extends StatelessWidget {
  const _MiniPlayerContent({
    required this.session,
    required this.onTogglePlayPause,
    required this.onOpenQueue,
    this.onTap,
    this.onClose,
    super.key,
  });

  final PlaybackSessionState session;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onOpenQueue;
  final VoidCallback? onTap;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final track = session.currentTrack!;
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      label: 'Mini player: ${track.title} by ${track.artist}',
      container: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(AppSpacing.xs, 0, AppSpacing.xs, AppSpacing.xs),
        decoration: BoxDecoration(
          color: surfaces.surfaceHigh,
          borderRadius: AppSpacing.borderRadiusMd,
          border: Border.all(color: surfaces.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: onTap,
              child: SizedBox(
                height: AppSpacing.miniPlayerHeight - 2,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: ArtworkSurface(
                          tone: track.artwork,
                          borderRadius: AppSpacing.borderRadiusSm,
                          iconSize: 18,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    track.title,
                                    style: textTheme.titleSmall!
                                        .copyWith(color: surfaces.textPrimary),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (session.isPreviewSession) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: surfaces.warningContainer,
                                      borderRadius: AppSpacing.borderRadiusXs,
                                    ),
                                    child: Text(
                                      'UI PREVIEW',
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w700,
                                        color: surfaces.warning,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              '${track.artist} · ${AppFormatters.formatDuration(track.duration)}',
                              style: textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: session.isPlaying ? 'Pause' : 'Play',
                        onPressed: onTogglePlayPause,
                        icon: Icon(
                          session.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: surfaces.textPrimary,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Open queue',
                        onPressed: onOpenQueue,
                        icon: Icon(
                          Icons.queue_music_rounded,
                          color: surfaces.textSecondary,
                        ),
                      ),
                      if (onClose != null)
                        IconButton(
                          tooltip: 'Dismiss mini-player',
                          onPressed: onClose,
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: surfaces.textTertiary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            LinearProgressIndicator(
              value: session.progress.clamp(0.0, 1.0),
              minHeight: 2,
              backgroundColor: surfaces.borderSubtle,
              valueColor: AlwaysStoppedAnimation<Color>(surfaces.accent),
            ),
          ],
        ),
      ),
    );
  }
}
