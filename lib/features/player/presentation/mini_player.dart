import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/converters.dart';
import '../../../core/database/daos/media_library_dao.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/glass.dart';
import '../../../shared/widgets/media_feed.dart';
import '../application/player_controller.dart';

/// Whether music is loaded, so there is a mini player to make room for.
final hasMusicProvider = Provider<bool>(
  (ref) => ref.watch(playerProvider.select((s) => s.item?.isVideo == false)),
);

/// The playing song in a glass bar above the navigation. Tap to open it, swipe it
/// away to stop.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  static const double height = 60;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(playerProvider);
    final item = s.item;
    if (item == null || item.isVideo) return const SizedBox.shrink();
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;
    final player = ref.read(playerProvider.notifier);
    final total = s.duration?.inMilliseconds ?? 0;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);

    return Dismissible(
      key: const ValueKey('mini-player'),
      onDismissed: (_) => unawaited(player.stop()),
      child: SizedBox(
        height: height,
        child: GlassSurface(
          borderRadius: AppSpacing.borderRadiusLg,
          child: InkWell(
            onTap: () => unawaited(context.push(AppRoutes.nowPlaying)),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, AppSpacing.xxs, 0),
                  child: Row(
                    children: [
                      SizedBox.square(
                        dimension: 42,
                        child: MediaThumb(
                          key: ValueKey(item.id),
                          contentUri: item.uri,
                          type: MediaType.audio,
                          borderRadius: AppSpacing.borderRadiusSm,
                          iconSize: 20,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: scaler,
                              style: textTheme.titleSmall,
                            ),
                            Text(
                              s.problem != null
                                  ? "Can't be played"
                                  : item.artist ?? s.artist ?? MediaLibraryDao.unknownArtist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: scaler,
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: s.playing ? 'Pause' : 'Play',
                        onPressed: () => unawaited(player.playPause()),
                        color: surfaces.textPrimary,
                        icon: Icon(s.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                      ),
                      IconButton(
                        tooltip: 'Next song',
                        onPressed: () => unawaited(player.next()),
                        color: surfaces.textPrimary,
                        icon: const Icon(Icons.skip_next_rounded),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: AppSpacing.lg,
                  right: AppSpacing.lg,
                  bottom: 0,
                  child: ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: total <= 0
                          ? 0
                          : (s.position.inMilliseconds / total).clamp(0.0, 1.0),
                      minHeight: 2,
                      color: surfaces.accent,
                      backgroundColor: Colors.transparent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
