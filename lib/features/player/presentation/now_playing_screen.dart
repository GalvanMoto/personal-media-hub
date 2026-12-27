import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/converters.dart';
import '../../../core/database/daos/media_library_dao.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/media_actions.dart';
import '../../../shared/widgets/action_sheets.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/glass.dart';
import '../../../shared/widgets/media_feed.dart';
import '../application/player_controller.dart';
import 'player_widgets.dart';

/// The playing song, large. Beside each other in landscape, stacked in portrait.
class NowPlayingScreen extends ConsumerWidget {
  const NowPlayingScreen({super.key});

  void _showMore(BuildContext context, WidgetRef ref, PlayerItem item) {
    final player = ref.read(playerProvider.notifier);
    final fileId = item.fileId;
    unawaited(
      showActionSheet(
        context,
        title: item.title,
        actions: [
          SheetAction(
            icon: Icons.speed_rounded,
            label: 'Playback speed',
            onTap: () => unawaited(showSpeedSheet(context, ref)),
          ),
          if (fileId != null)
            SheetAction(
              icon: Icons.playlist_add_rounded,
              label: 'Add to playlist',
              onTap: () => unawaited(addSongsToPlaylist(context, ref, [fileId])),
            ),
          SheetAction(
            icon: Icons.open_in_new_rounded,
            label: 'Open in another app',
            onTap: () {
              unawaited(player.pause());
              unawaited(
                openInAnotherApp(
                  context,
                  ref,
                  contentUri: item.uri,
                  mimeType: item.mimeType ?? 'audio/*',
                ),
              );
            },
          ),
          SheetAction(
            icon: Icons.stop_rounded,
            label: 'Stop playing',
            onTap: () {
              unawaited(player.stop());
              unawaited(Navigator.of(context).maybePop());
            },
          ),
        ],
      ),
    );
  }

  void _showQueue(BuildContext context, WidgetRef ref) {
    final player = ref.read(playerProvider.notifier);
    final s = ref.read(playerProvider);
    // From the playing song on: a long list would otherwise open far from it.
    final upcoming = s.items.indexed.skip(s.index).take(60).toList(growable: false);
    unawaited(
      showAppSheet<void>(
        context,
        title: 'Playing next',
        subtitle: s.shuffle ? 'Shuffle is on, so the order will differ' : null,
        children: (context) => [
          for (final (i, item) in upcoming)
            AppRow(
              title: item.title,
              subtitle: item.artist,
              subtitleLines: 1,
              titleColor: i == s.index ? context.surfaces.accent : null,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 8),
              onTap: () {
                unawaited(player.skipTo(i));
                Navigator.of(context).pop();
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(playerProvider);
    final item = s.item;
    if (item == null || item.isVideo) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: AppEmptyState(
            icon: Icons.music_note_rounded,
            title: 'Nothing is playing',
            description: 'Pick a song in Music to start.',
          ),
        ),
      );
    }
    final top = Row(
      children: [
        RoundIconButton(
          icon: Icons.keyboard_arrow_down_rounded,
          tooltip: 'Close player',
          onPressed: () => unawaited(Navigator.of(context).maybePop()),
        ),
        const Spacer(),
        RoundIconButton(
          icon: Icons.speaker_group_outlined,
          tooltip: 'Play on',
          onPressed: () => unawaited(showOutputsSheet(context)),
        ),
        const SizedBox(width: AppSpacing.xs),
        if (s.items.length > 1)
          RoundIconButton(
            icon: Icons.queue_music_rounded,
            tooltip: 'Playing next',
            onPressed: () => _showQueue(context, ref),
          ),
        const SizedBox(width: AppSpacing.xs),
        RoundIconButton(
          icon: Icons.more_horiz_rounded,
          tooltip: 'More',
          onPressed: () => _showMore(context, ref, item),
        ),
      ],
    );
    final artwork = AspectRatio(
      aspectRatio: 1,
      child: MediaThumb(
        key: ValueKey(item.id),
        contentUri: item.uri,
        type: MediaType.audio,
        borderRadius: AppSpacing.borderRadiusSheet,
        iconSize: 72,
      ),
    );

    return Scaffold(
      body: SafeArea(
        minimum: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Column(
            children: [
              const SizedBox(height: AppSpacing.xs),
              top,
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final wide = box.maxWidth > box.maxHeight;
                    final controls = _Controls(item: item, snapshot: s);
                    if (wide) {
                      return Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                            child: SizedBox(
                              width: math.min(box.maxHeight, box.maxWidth * 0.4),
                              child: Center(child: artwork),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xl),
                          Expanded(
                            child: Center(child: SingleChildScrollView(child: controls)),
                          ),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 520),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                                child: artwork,
                              ),
                            ),
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: controls,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Controls extends ConsumerWidget {
  const _Controls({required this.item, required this.snapshot});

  final PlayerItem item;
  final PlayerSnapshot snapshot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;
    final player = ref.read(playerProvider.notifier);
    final s = snapshot;
    final fileId = item.fileId;
    final favorite =
        fileId != null && (ref.watch(isFavoriteProvider(fileId)).asData?.value ?? false);
    final problem = s.problem;

    Widget toggle(IconData icon, String label, {required bool on, required VoidCallback onTap}) =>
        IconButton(
          tooltip: label,
          onPressed: onTap,
          icon: Icon(icon, size: 24),
          color: on ? surfaces.accent : surfaces.textSecondary,
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.artist ?? s.artist ?? MediaLibraryDao.unknownArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyLarge!.copyWith(color: surfaces.textSecondary),
                  ),
                ],
              ),
            ),
            if (fileId != null)
              toggle(
                favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                favorite ? 'Remove from favorites' : 'Add to favorites',
                on: favorite,
                onTap: () => unawaited(toggleFavorite(context, ref, fileId)),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (problem != null || s.soundUnsupported)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Text(
              describeProblem(problem ?? PlayerProblem.unsupported),
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium!.copyWith(color: surfaces.error),
            ),
          )
        else
          SeekBar(
            position: s.position,
            duration: s.duration,
            onSeek: (to) => unawaited(player.seekTo(to)),
          ),
        const SizedBox(height: AppSpacing.xs),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              toggle(
                Icons.shuffle_rounded,
                s.shuffle ? 'Turn shuffle off' : 'Shuffle',
                on: s.shuffle,
                onTap: () => unawaited(player.setShuffle(!s.shuffle)),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton(
                tooltip: 'Previous',
                iconSize: 38,
                color: surfaces.textPrimary,
                onPressed: () => unawaited(player.previous()),
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              const SizedBox(width: AppSpacing.xs),
              PressScale(
                scale: 0.9,
                child: IconButton.filled(
                  tooltip: s.playing ? 'Pause' : 'Play',
                  onPressed: () => unawaited(player.playPause()),
                  style: IconButton.styleFrom(fixedSize: const Size.square(72)),
                  iconSize: 40,
                  icon: Icon(s.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton(
                tooltip: 'Next',
                iconSize: 38,
                color: surfaces.textPrimary,
                onPressed: () => unawaited(player.next()),
                icon: const Icon(Icons.skip_next_rounded),
              ),
              const SizedBox(width: AppSpacing.xs),
              toggle(
                s.repeat == RepeatModeDto.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                switch (s.repeat) {
                  RepeatModeDto.off => 'Repeat all',
                  RepeatModeDto.all => 'Repeat this song',
                  RepeatModeDto.one => 'Turn repeat off',
                },
                on: s.repeat != RepeatModeDto.off,
                onTap: () => unawaited(player.cycleRepeat()),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
