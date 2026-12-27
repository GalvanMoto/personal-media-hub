import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/media_actions.dart';
import '../application/player_controller.dart';
import 'player_widgets.dart';

/// A video over the whole screen. Tap for controls, double-tap a side to skip, spread two
/// fingers to fill the screen and pinch to see the whole picture again.
class VideoPlayerScreen extends ConsumerStatefulWidget {
  const VideoPlayerScreen({required this.item, super.key});

  final PlayerItem item;

  @override
  ConsumerState<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends ConsumerState<VideoPlayerScreen> {
  static const Duration _skip = Duration(seconds: 10);
  static const Duration _hideAfter = Duration(seconds: 4);

  late final PlayerController _player = ref.read(playerProvider.notifier);
  late final Widget _surface = ref.read(playbackPlatformProvider).videoSurface();
  late final AppLifecycleListener _lifecycle;

  Timer? _hideTimer;
  bool _controls = true;
  bool _fill = false;
  bool? _landscape;
  Offset _doubleTapAt = Offset.zero;
  double _pinch = 1;

  /// Where the video continued from, until that notice is gone.
  Duration? _resumedAt;

  @override
  void initState() {
    super.initState();
    // Without a window there is nothing to watch, and Android takes the picture away.
    _lifecycle = AppLifecycleListener(onHide: () => unawaited(_player.pause()));
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
    // The player's state may not change while this page is still being built.
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_start()));
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _lifecycle.dispose();
    unawaited(SystemChrome.setPreferredOrientations(const []));
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    final player = _player;
    scheduleMicrotask(() => unawaited(player.stop()));
    super.dispose();
  }

  Future<void> _start() async {
    if (!mounted) return;
    final start = await _player.open([widget.item]);
    if (!mounted) return;
    if (start > Duration.zero) setState(() => _resumedAt = start);
    _hideSoon();
  }

  void _hideSoon() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_hideAfter, () {
      if (!mounted) return;
      setState(() {
        _resumedAt = null;
        if (ref.read(playerProvider).playing) _controls = false;
      });
    });
  }

  void _toggleControls() {
    setState(() => _controls = !_controls);
    if (_controls) _hideSoon();
  }

  /// Runs an action from the controls and keeps them up a little longer.
  void _do(Future<void> action) {
    unawaited(action);
    _hideSoon();
  }

  void _doubleTap(double width) {
    final third = _doubleTapAt.dx / width;
    _do(
      third < 1 / 3
          ? _player.seekBy(-_skip)
          : third > 2 / 3
              ? _player.seekBy(_skip)
              : _player.playPause(),
    );
  }

  void _turn({required bool landscape}) {
    _landscape = landscape;
    unawaited(
      SystemChrome.setPreferredOrientations(
        landscape
            ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
            : const [DeviceOrientation.portraitUp],
      ),
    );
  }

  void _openElsewhere() {
    unawaited(_player.pause());
    unawaited(
      openInAnotherApp(
        context,
        ref,
        contentUri: widget.item.uri,
        mimeType: widget.item.mimeType ?? 'video/*',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(playerProvider.select((s) => s.aspectRatio), (_, ratio) {
      // Turned once to suit the video. After that the rotate button decides.
      if (ratio != null && _landscape == null) _turn(landscape: ratio > 1);
    });
    ref.listen(playerProvider.select((s) => s.playing), (_, playing) {
      if (playing) {
        _hideSoon();
      } else {
        setState(() => _controls = true);
      }
    });
    final s = ref.watch(playerProvider);
    final problem = s.problem;
    final controls = _controls || problem != null;
    final fade = AppMotion.effective(context, AppMotion.fast);

    return Theme(
      data: AppTheme.build(AppThemePreset.amoled),
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: Colors.black,
          body: LayoutBuilder(
            builder: (context, constraints) => Stack(
              fit: StackFit.expand,
              children: [
                _picture(s, constraints.biggest),
                Semantics(
                  label: controls ? 'Hide controls' : 'Show controls',
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _toggleControls,
                    onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
                    onDoubleTap: () => _doubleTap(constraints.maxWidth),
                    onScaleStart: (_) => _pinch = 1,
                    onScaleUpdate: (d) {
                      if (d.pointerCount > 1) _pinch = d.scale;
                    },
                    onScaleEnd: (_) {
                      final fill = _pinch > 1.12 || (_fill && _pinch > 0.9);
                      _pinch = 1;
                      if (fill != _fill) setState(() => _fill = fill);
                    },
                  ),
                ),
                IgnorePointer(
                  ignoring: !controls,
                  child: AnimatedOpacity(
                    opacity: controls ? 1 : 0,
                    duration: fade,
                    child: ExcludeSemantics(
                      excluding: !controls,
                      child: _overlay(context, s, compact: constraints.maxHeight < 500),
                    ),
                  ),
                ),
                // Above the controls, whose shade would dim the text.
                if (s.subtitle.isNotEmpty) _subtitles(s.subtitle, raised: controls),
                if (s.buffering && problem == null)
                  const IgnorePointer(
                    child: Center(
                      child: SizedBox.square(
                        dimension: 84,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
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

  Widget _picture(PlayerSnapshot s, Size screen) {
    final ratio = s.aspectRatio ?? 16 / 9;
    final size = applyBoxFit(
      BoxFit.contain,
      Size(ratio, 1),
      screen,
    ).destination;
    final scale = _fill
        ? (screen.width / size.width > screen.height / size.height
            ? screen.width / size.width
            : screen.height / size.height)
        : 1.0;
    return OverflowBox(
      maxWidth: double.infinity,
      maxHeight: double.infinity,
      child: SizedBox(width: size.width * scale, height: size.height * scale, child: _surface),
    );
  }

  Widget _subtitles(String text, {required bool raised}) => IgnorePointer(
        child: SafeArea(
          child: AnimatedPadding(
            duration: AppMotion.effective(context, AppMotion.fast),
            padding: EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, raised ? 104 : 20),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                  shadows: [
                    Shadow(blurRadius: 3),
                    Shadow(blurRadius: 8),
                    Shadow(offset: Offset(0, 1), blurRadius: 1),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _overlay(BuildContext context, PlayerSnapshot s, {required bool compact}) {
    final textTheme = Theme.of(context).textTheme;
    final problem = s.problem;
    final resumed = _resumedAt;
    final notice = s.pictureUnsupported
        ? "This phone can't show this video's picture. Only the sound plays."
        : s.soundUnsupported
            ? "This phone can't play this video's sound."
            : null;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xB3000000), Color(0x33000000), Color(0x33000000), Color(0xCC000000)],
          stops: [0, 0.28, 0.62, 1],
        ),
      ),
      child: SafeArea(
        minimum: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Column(
            children: [
              Row(
                children: [
                  _button(
                    Icons.arrow_back_rounded,
                    'Back',
                    () => unawaited(Navigator.of(context).maybePop()),
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Expanded(
                    child: Text(
                      widget.item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium!.copyWith(color: Colors.white),
                    ),
                  ),
                  _button(Icons.subtitles_outlined, 'Sound and subtitles', () {
                    _hideTimer?.cancel();
                    unawaited(showTracksSheet(context, ref).whenComplete(_resumeHiding));
                  }),
                  _button(Icons.speaker_group_outlined, 'Play on', () {
                    _hideTimer?.cancel();
                    unawaited(showOutputsSheet(context).whenComplete(_resumeHiding));
                  }),
                  _button(Icons.speed_rounded, 'Speed, now ${speedLabel(s.speed)}', () {
                    _hideTimer?.cancel();
                    unawaited(showSpeedSheet(context, ref).whenComplete(_resumeHiding));
                  }),
                  _button(Icons.open_in_new_rounded, 'Open in another app', _openElsewhere),
                ],
              ),
              Expanded(
                child: Center(
                  child: problem != null
                      ? _problem(context, problem)
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _button(
                              Icons.replay_10_rounded,
                              'Back 10 seconds',
                              () => _do(_player.seekBy(-_skip)),
                              size: 34,
                            ),
                            const SizedBox(width: AppSpacing.xl),
                            _button(
                              s.ended
                                  ? Icons.replay_rounded
                                  : s.playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                              s.ended ? 'Play again' : (s.playing ? 'Pause' : 'Play'),
                              () => _do(_player.playPause()),
                              size: compact ? 46 : 54,
                            ),
                            const SizedBox(width: AppSpacing.xl),
                            _button(
                              Icons.forward_10_rounded,
                              'Forward 10 seconds',
                              () => _do(_player.seekBy(_skip)),
                              size: 34,
                            ),
                          ],
                        ),
                ),
              ),
              if (notice != null)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  child: Text(
                    notice,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium!.copyWith(color: Colors.white),
                  ),
                )
              else if (resumed != null && problem == null)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: () {
                    setState(() => _resumedAt = null);
                    _do(_player.seekTo(Duration.zero));
                  },
                  child: Text(
                    'Continued from ${AppFormatters.formatDuration(resumed)}. Start over',
                  ),
                ),
              if (problem == null)
                Row(
                  children: [
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: SeekBar(
                        position: s.position,
                        duration: s.duration,
                        color: Colors.white,
                        textColor: Colors.white,
                        onDragging: (dragging) =>
                            dragging ? _hideTimer?.cancel() : _hideSoon(),
                        onSeek: (to) => unawaited(_player.seekTo(to)),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    _button(
                      _fill ? Icons.fit_screen_outlined : Icons.crop_free_rounded,
                      _fill ? 'Fit whole picture' : 'Fill the screen',
                      () {
                        setState(() => _fill = !_fill);
                        _hideSoon();
                      },
                    ),
                    _button(Icons.screen_rotation_rounded, 'Rotate', () {
                      _turn(
                        landscape: MediaQuery.orientationOf(context) == Orientation.portrait,
                      );
                      _hideSoon();
                    }),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _resumeHiding() {
    if (mounted) _hideSoon();
  }

  Widget _problem(BuildContext context, PlayerProblem problem) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Text(
                describeProblem(problem),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium!.copyWith(color: Colors.white),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.sm,
              children: [
                FilledButton(
                  onPressed: () => unawaited(_player.play()),
                  child: const Text('Try again'),
                ),
                if (problem != PlayerProblem.missing)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: _openElsewhere,
                    child: const Text('Open in another app'),
                  ),
              ],
            ),
          ],
        ),
      );

  Widget _button(IconData icon, String label, VoidCallback onPressed, {double size = 24}) =>
      IconButton(
        tooltip: label,
        onPressed: onPressed,
        iconSize: size,
        color: Colors.white,
        icon: Icon(icon),
      );
}
