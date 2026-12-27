import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

/// Displays a REAL disk-cached thumbnail generated natively from Android MediaStore.
/// Falls back honestly to a clean minimal icon surface if unavailable or unreadable.
class RealThumbnail extends ConsumerWidget {
  const RealThumbnail({
    required this.contentUri,
    required this.mediaType,
    this.borderRadius = AppSpacing.borderRadiusMd,
    this.fallbackIcon = Icons.broken_image_outlined,
    this.iconSize = 24,
    super.key,
  });

  final String contentUri;
  final String mediaType;
  final BorderRadius borderRadius;
  final IconData fallbackIcon;
  final double iconSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final edgePx = ref.watch(appPreferencesProvider).asData?.value.thumbnailEdgePx ?? 320;
    final pathAsync = ref.watch(
      thumbnailPathProvider(
        ThumbnailRequest(contentUri: contentUri, mediaType: mediaType, edgePx: edgePx),
      ),
    );
    final surfaces = context.surfaces;

    return ClipRRect(
      borderRadius: borderRadius,
      child: ColoredBox(
        color: surfaces.surfaceHigh,
        child: pathAsync.when(
          data: (path) {
            if (path == null || path.isEmpty) {
              return Center(
                child: Icon(fallbackIcon, size: iconSize, color: surfaces.textTertiary),
              );
            }
            return Image.file(
              File(path),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              gaplessPlayback: true,
              frameBuilder: (context, image, frame, wasReady) => wasReady
                  ? image
                  : AnimatedOpacity(
                      opacity: frame == null ? 0 : 1,
                      duration: AppMotion.effective(context, AppMotion.medium),
                      curve: AppMotion.standard,
                      child: image,
                    ),
              errorBuilder: (_, _, _) => Center(
                child: Icon(fallbackIcon, size: iconSize, color: surfaces.textTertiary),
              ),
            );
          },
          loading: () => const SizedBox.expand(),
          error: (_, _) => Center(
            child: Icon(fallbackIcon, size: iconSize, color: surfaces.textTertiary),
          ),
        ),
      ),
    );
  }
}
