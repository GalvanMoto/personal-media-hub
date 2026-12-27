import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

/// Hairline that catches light at two opposite corners and fades between them.
class ContourPainter extends CustomPainter {
  const ContourPainter({required this.borderRadius, required this.brightness, this.selected});

  final BorderRadius borderRadius;
  final Brightness brightness;

  /// When set, draws an even outline in this colour instead.
  final Color? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final width = selected == null ? 0.8 : 2.0;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final color = selected;
    if (color != null) {
      paint.color = color;
    } else {
      final base = brightness == Brightness.dark ? Colors.white : Colors.black;
      final strength = brightness == Brightness.dark ? 1.0 : 0.45;
      paint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          base.withValues(alpha: 0.24 * strength),
          base.withValues(alpha: 0.05 * strength),
          base.withValues(alpha: 0.15 * strength),
        ],
      ).createShader(rect);
    }
    canvas.drawRRect(borderRadius.toRRect(rect).deflate(width / 2), paint);
  }

  @override
  bool shouldRepaint(ContourPainter old) =>
      old.borderRadius != borderRadius || old.brightness != brightness || old.selected != selected;
}

/// Glass for things that float above content: what is behind it is blurred, its
/// colours glow through, and light falls on the top edge. Cards that hold content stay
/// solid so text is always easy to read.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.borderRadius = AppSpacing.borderRadiusPill,
    this.color,
    super.key,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final Color? color;

  static ImageFilter _filter(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return ImageFilter.compose(
      // Richer colour, held back in the dark so white labels stay readable on it.
      outer: ColorFilter.matrix(_vivid(saturation: 1.7, gain: dark ? 0.72 : 1.06)),
      inner: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
    );
  }

  static final ImageFilter _darkFilter = _filter(Brightness.dark);
  static final ImageFilter _lightFilter = _filter(Brightness.light);

  static List<double> _vivid({required double saturation, required double gain}) {
    const r = 0.213, g = 0.715, b = 0.072;
    final keep = saturation * gain;
    final mix = (1 - saturation) * gain;
    return [
      mix * r + keep, mix * g, mix * b, 0, 0, //
      mix * r, mix * g + keep, mix * b, 0, 0, //
      mix * r, mix * g, mix * b + keep, 0, 0, //
      0, 0, 0, 1, 0, //
    ];
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final tint = color ?? context.surfaces.surfaceElevated.withValues(alpha: dark ? 0.6 : 0.66);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.4 : 0.12),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: CustomPaint(
        foregroundPainter: ContourPainter(borderRadius: borderRadius, brightness: brightness),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: BackdropFilter(
            filter: dark ? _darkFilter : _lightFilter,
            child: Material(
              color: tint,
              child: Ink(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.55],
                    colors: [
                      Colors.white.withValues(alpha: dark ? 0.09 : 0.4),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lets content run on beneath a bar: sharp below it, softer and dimmer towards the
/// top, with no line where the bar ends.
class EdgeBlur extends StatelessWidget {
  const EdgeBlur({required this.strength, super.key});

  /// From 0, nothing, to 1.
  final double strength;

  static const List<({int share, double sigma})> _bands = [
    (share: 11, sigma: 18),
    (share: 5, sigma: 8),
    (share: 4, sigma: 3),
  ];

  @override
  Widget build(BuildContext context) {
    final background = context.surfaces.background;
    Color veil(double alpha) => background.withValues(alpha: alpha * strength);
    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          children: [
            for (final band in _bands)
              Expanded(
                flex: band.share,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: band.sigma * strength,
                      sigmaY: band.sigma * strength,
                      tileMode: TileMode.mirror,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
          ],
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, 0.6, 1],
              colors: [veil(0.86), veil(0.62), veil(0)],
            ),
          ),
        ),
      ],
    );
  }
}

/// Eases its child down a little while pressed, then springs back.
class PressScale extends StatefulWidget {
  const PressScale({required this.child, this.enabled = true, this.scale = 0.96, super.key});

  final Widget child;
  final bool enabled;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool value) {
    if (mounted && _down != value) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: AppMotion.effective(context, _down ? AppMotion.fast : AppMotion.medium),
        curve: _down ? AppMotion.standard : AppMotion.elastic,
        child: widget.child,
      ),
    );
  }
}

/// Round 40 dp button in a 48 dp touch area.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.background,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return PressScale(
      enabled: onPressed != null,
      scale: 0.9,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 21),
        style: IconButton.styleFrom(
          foregroundColor: color ?? surfaces.textPrimary,
          backgroundColor: background ?? surfaces.surfaceHigh.withValues(alpha: 0.8),
          fixedSize: const Size(40, 40),
          minimumSize: const Size(40, 40),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
    );
  }
}
