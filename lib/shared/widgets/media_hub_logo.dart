import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Original minimal geometric brand mark for Personal Media Hub.
class MediaHubLogo extends StatelessWidget {
  const MediaHubLogo({
    this.size = 32,
    super.key,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Semantics(
      label: 'Personal Media Hub logo',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: surfaces.surfaceHigh,
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(color: surfaces.border),
        ),
        child: CustomPaint(
          painter: _LogoGlyphPainter(
            primary: surfaces.accent,
            secondary: surfaces.secondary,
          ),
        ),
      ),
    );
  }
}

class _LogoGlyphPainter extends CustomPainter {
  const _LogoGlyphPainter({
    required this.primary,
    required this.secondary,
  });

  final Color primary;
  final Color secondary;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final barPaint = Paint()..color = secondary;
    final barRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.25, h * 0.26, w * 0.09, h * 0.48),
      Radius.circular(w * 0.045),
    );
    canvas.drawRRect(barRect, barPaint);

    final playPath = Path()
      ..moveTo(w * 0.42, h * 0.26)
      ..lineTo(w * 0.78, h * 0.50)
      ..lineTo(w * 0.42, h * 0.74)
      ..close();
    canvas.drawPath(playPath, Paint()..color = primary);
  }

  @override
  bool shouldRepaint(covariant _LogoGlyphPainter oldDelegate) =>
      oldDelegate.primary != primary || oldDelegate.secondary != secondary;
}
