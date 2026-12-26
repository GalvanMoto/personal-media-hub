import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/music_cards.dart';

/// Shared playback queue modal sheet accessible from Music screen and MiniPlayer.
class QueueBottomSheet extends ConsumerWidget {
  const QueueBottomSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const QueueBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(playbackSessionProvider);
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.72),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Playback Queue', style: textTheme.titleLarge),
                        Text(
                          session.isPreviewSession
                              ? 'UI preview queue — Media3 audio engine arrives in Phase 3'
                              : '${session.queue.length} queued',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (session.queue.isNotEmpty)
                    TextButton(
                      onPressed: () {
                        ref.read(playbackSessionProvider.notifier).clear();
                        Navigator.of(context).pop();
                      },
                      child: const Text('Clear'),
                    ),
                ],
              ),
            ),
            const Divider(),
            if (session.queue.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: AppEmptyState(
                  icon: Icons.queue_music_rounded,
                  title: 'Queue Is Empty',
                  description: 'Select an audio track to populate the shared mini-player queue.',
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  itemCount: session.queue.length,
                  itemBuilder: (_, index) {
                    final track = session.queue[index];
                    final isCurrent = session.currentTrack?.id == track.id;
                    return SongTile(
                      track: track,
                      isCurrent: isCurrent,
                      isPlaying: isCurrent && session.isPlaying,
                      onTap: () => ref
                          .read(playbackSessionProvider.notifier)
                          .selectTrack(track, queue: session.queue),
                      onMoreTap: () =>
                          ref.read(playbackSessionProvider.notifier).removeFromQueue(track.id),
                    );
                  },
                ),
              ),
            Divider(color: surfaces.borderSubtle),
          ],
        ),
      ),
    );
  }
}
