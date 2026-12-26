import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../models/media_models.dart';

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

/// Restrained tonal artwork surface used for preview fixtures and missing thumbnails.
/// Avoids bundling large raster demo images in the APK.
class ArtworkSurface extends StatelessWidget {
  const ArtworkSurface({
    required this.tone,
    this.borderRadius = AppSpacing.borderRadiusMd,
    this.iconSize = 28,
    this.showPreviewTag = false,
    super.key,
  });

  final ArtworkTone tone;
  final BorderRadius borderRadius;
  final double iconSize;
  final bool showPreviewTag;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [tone.start, tone.end],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Icon(
                tone.symbol,
                size: iconSize,
                color: tone.accent.withValues(alpha: 0.78),
              ),
            ),
            if (showPreviewTag)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.62),
                    borderRadius: AppSpacing.borderRadiusXs,
                  ),
                  child: const Text(
                    'PREVIEW',
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Compact badge clearly identifying UI preview data mode.
class PreviewModeBanner extends StatelessWidget {
  const PreviewModeBanner({
    this.onDisable,
    super.key,
  });

  final VoidCallback? onDisable;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: surfaces.warningContainer,
        borderRadius: AppSpacing.borderRadiusMd,
        border: Border.all(color: surfaces.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.visibility_outlined, size: 16, color: surfaces.warning),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              'UI Preview Data active — not real indexed files.',
              style: Theme.of(context).textTheme.bodySmall!.copyWith(
                    color: surfaces.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
          if (onDisable != null)
            TextButton(
              onPressed: onDisable,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 32),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                foregroundColor: surfaces.warning,
              ),
              child: const Text('Turn off'),
            ),
        ],
      ),
    );
  }
}
