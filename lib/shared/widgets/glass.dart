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

/// Frosted surface for things that float above content. Cards that hold content
/// stay solid so text is always easy to read.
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

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final tint = color ?? context.surfaces.surfaceElevated.withValues(alpha: 0.74);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: brightness == Brightness.dark ? 0.4 : 0.1),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: CustomPaint(
        foregroundPainter: ContourPainter(borderRadius: borderRadius, brightness: brightness),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Material(color: tint, child: child),
          ),
        ),
      ),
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
