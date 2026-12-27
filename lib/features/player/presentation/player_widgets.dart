import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/widgets/action_sheets.dart';
import '../../../shared/widgets/app_group.dart';
import '../application/player_controller.dart';

/// What went wrong, and what to do about it.
String describeProblem(PlayerProblem problem) => switch (problem) {
      PlayerProblem.missing => 'This file is no longer on your phone.',
      PlayerProblem.noAccess => 'Android did not let the app read this file. '
          'Check access in Settings, under Permissions.',
      PlayerProblem.unsupported => "This phone can't decode this file. Another app may be able to.",
      PlayerProblem.other => 'Playback stopped unexpectedly. Try again.',
    };

/// Timeline that follows the finger while dragged, and jumps on release.
class SeekBar extends StatefulWidget {
  const SeekBar({
    required this.position,
    required this.duration,
    required this.onSeek,
    this.color,
    this.textColor,
    this.onDragging,
    super.key,
  });

  final Duration position;
  final Duration? duration;
  final ValueChanged<Duration> onSeek;
  final Color? color;
  final Color? textColor;

  /// Told when a drag starts and ends.
  final ValueChanged<bool>? onDragging;

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? _dragged;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final color = widget.color ?? surfaces.accent;
    final total = widget.duration?.inMilliseconds.toDouble() ?? 0;
    final value =
        (_dragged ?? widget.position.inMilliseconds.toDouble()).clamp(0.0, math.max(total, 0.0));
    final style = Theme.of(context).textTheme.labelMedium!.copyWith(
      color: widget.textColor ?? surfaces.textSecondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    String time(double ms) => AppFormatters.formatDuration(Duration(milliseconds: ms.round()));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 4,
            activeTrackColor: color,
            inactiveTrackColor: color.withValues(alpha: 0.24),
            disabledActiveTrackColor: color.withValues(alpha: 0.24),
            disabledInactiveTrackColor: color.withValues(alpha: 0.24),
            thumbColor: color,
            disabledThumbColor: color.withValues(alpha: 0.4),
            overlayColor: color.withValues(alpha: 0.14),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
            trackShape: const RoundedRectSliderTrackShape(),
          ),
          child: Slider(
            value: value,
            max: math.max(total, 1),
            semanticFormatterCallback: (v) => '${time(v)} of ${time(total)}',
            onChangeStart: total <= 0 ? null : (_) => widget.onDragging?.call(true),
            onChanged: total <= 0 ? null : (v) => setState(() => _dragged = v),
            onChangeEnd: total <= 0
                ? null
                : (v) {
                    widget.onSeek(Duration(milliseconds: v.round()));
                    setState(() => _dragged = null);
                    widget.onDragging?.call(false);
                  },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(time(value), style: style),
              Text(total <= 0 ? '--:--' : time(total), style: style),
            ],
          ),
        ),
      ],
    );
  }
}

const List<double> _speeds = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2];

String speedLabel(double speed) {
  final text = speed.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return '$text×';
}

Future<void> showSpeedSheet(BuildContext context, WidgetRef ref) async {
  final player = ref.read(playerProvider.notifier);
  final picked = await showChoiceSheet<double>(
    context,
    title: 'Playback speed',
    options: _speeds,
    labelBuilder: (s) => s == 1 ? 'Normal' : speedLabel(s),
    selected: ref.read(playerProvider).speed,
  );
  if (picked != null) await player.setSpeed(picked);
}

/// Picks the language or version of the sound, and the subtitles.
Future<void> showTracksSheet(BuildContext context, WidgetRef ref) {
  final player = ref.read(playerProvider.notifier);
  final snapshot = ref.read(playerProvider);
  final subtitlesOn = snapshot.textTracks.any((t) => t.selected);

  return showAppSheet<void>(
    context,
    title: 'Sound and subtitles',
    children: (context) {
      Widget heading(String text) => Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 2),
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .labelLarge!
                  .copyWith(color: context.surfaces.textSecondary),
            ),
          );
      Widget choice(String name, {required bool selected, String? note, VoidCallback? onTap}) =>
          AppRow(
            title: name,
            subtitle: note,
            titleColor: onTap == null
                ? context.surfaces.textTertiary
                : (selected ? context.surfaces.accent : null),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 10),
            trailing:
                selected ? Icon(Icons.check_rounded, color: context.surfaces.accent) : null,
            onTap: onTap == null
                ? null
                : () {
                    onTap();
                    Navigator.of(context).pop();
                  },
          );
      Widget track(PlayerTrack t, String unsupported) => choice(
            t.name,
            selected: t.selected && t.supported,
            note: t.supported ? null : unsupported,
            onTap: t.supported ? () => unawaited(player.selectTrack(t)) : null,
          );

      return [
        heading('Sound'),
        if (snapshot.audioTracks.isEmpty) choice('This video has no sound', selected: false),
        for (final t in snapshot.audioTracks) track(t, "This phone can't play it"),
        heading('Subtitles'),
        if (snapshot.textTracks.isEmpty)
          choice('None in this file', selected: false)
        else
          choice(
            'Off',
            selected: !subtitlesOn,
            onTap: () => unawaited(player.disableSubtitles()),
          ),
        for (final t in snapshot.textTracks) track(t, "Stored as pictures, which can't be shown"),
      ];
    },
  );
}
