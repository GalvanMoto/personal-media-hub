import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';

/// Displays a REAL disk-cached thumbnail generated natively from Android MediaStore.
/// Falls back honestly to a clean minimal icon surface if unavailable or unreadable.
class RealThumbnail extends ConsumerStatefulWidget {
  const RealThumbnail({
    required this.contentUri,
    required this.mediaType,
    this.borderRadius = BorderRadius.zero,
    this.fallbackIcon = Icons.broken_image_outlined,
    this.iconSize = 24,
    this.size,
    super.key,
  });

  final String contentUri;
  final String mediaType;
  final BorderRadius borderRadius;
  final IconData fallbackIcon;
  final double iconSize;

  /// Longest side it is shown at. Small tiles then load small pictures and large tiles sharp ones.
  final double? size;

  static const List<int> _edges = [192, 320, 512, 768, 1024];

  /// Picture size in pixels for a tile of [size].
  static int edgeFor(double? size, double pixelRatio, {required bool high}) {
    if (size == null) return high ? 512 : 320;
    final needed = size * pixelRatio * 0.9;
    final fit = _edges.indexWhere((edge) => edge >= needed);
    final index = fit < 0 ? 3 : fit.clamp(0, 3);
    return _edges[index + (high ? 1 : 0)];
  }

  @override
  ConsumerState<RealThumbnail> createState() => _RealThumbnailState();
}

class _RealThumbnailState extends ConsumerState<RealThumbnail> {
  /// Already on screen, so a sharper version replaces it without fading in again.
  bool _shown = false;
  Timer? _later;
  String? _started;
  Timer? _again;

  /// Pictures read at the same time while scrolling fast.
  static const int _atOnce = 40;

  @override
  void dispose() {
    _later?.cancel();
    _again?.cancel();
    super.dispose();
  }

  /// Tiles that fly past show the small picture kept for every file; the sharp one is
  /// only loaded for those it stops at.
  bool _fliesPast(ThumbnailRequest request) {
    if (ref.exists(thumbnailPathProvider(request)) ||
        !Scrollable.recommendDeferredLoadingForContext(context)) {
      return false;
    }
    _later ??= Timer(const Duration(milliseconds: 60), () {
      _later = null;
      if (mounted) setState(() {});
    });
    return true;
  }

  /// Flutter's [Image] loads nothing during a fast scroll unless it is loading already, so
  /// it is started here. These pictures are small enough to keep up.
  void _loadWhileScrolling(ImageProvider picture, String path) {
    if (_started == path || !Scrollable.recommendDeferredLoadingForContext(context)) return;
    if (PaintingBinding.instance.imageCache.pendingImageCount >= _atOnce) {
      // A queue would fill with tiles that are gone by their turn. Those still on screen
      // in a moment ask again.
      _again ??= Timer(const Duration(milliseconds: 24), () {
        _again = null;
        if (mounted) setState(() {});
      });
      return;
    }
    _started = path;
    unawaited(precacheImage(picture, context, onError: (_, _) {}));
  }

  @override
  void didUpdateWidget(RealThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contentUri != widget.contentUri) _shown = false;
  }

  @override
  Widget build(BuildContext context) {
    final high = ref.watch(
      appPreferencesProvider.select((p) => p.asData?.value.thumbnailQuality == 'high'),
    );
    final edge = RealThumbnail.edgeFor(
      widget.size,
      MediaQuery.devicePixelRatioOf(context),
      high: high,
    );
    final request = ThumbnailRequest(
      contentUri: widget.contentUri,
      mediaType: widget.mediaType,
      edgePx: edge,
    );
    final fliesPast = _fliesPast(request);
    final ready = ref.read(shownThumbnailsProvider).pathFor(widget.contentUri);
    final loaded = fliesPast && ready != null
        ? const AsyncLoading<String?>()
        : ref.watch(
            thumbnailPathProvider(
              fliesPast
                  ? ThumbnailRequest(
                      contentUri: widget.contentUri,
                      mediaType: widget.mediaType,
                      edgePx: RealThumbnail._edges.first,
                    )
                  : request,
            ),
          );
    final surfaces = context.surfaces;
    final path = loaded.asData?.value ?? ready;
    // Android may hand out a larger picture than asked for. Never keep more of it in
    // memory than the tile can show.
    final picture = path == null || path.isEmpty
        ? null
        : ResizeImage(
            FileImage(File(path)),
            width: edge,
            height: edge,
            policy: ResizeImagePolicy.fit,
          );
    if (picture != null) _loadWhileScrolling(picture, path!);
    final icon = Center(
      child: Icon(widget.fallbackIcon, size: widget.iconSize, color: surfaces.textTertiary),
    );

    final content = ColoredBox(
      color: surfaces.surfaceHigh,
      child: picture == null
          ? (loaded.isLoading ? const SizedBox.expand() : icon)
          : Image(
              image: picture,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              gaplessPlayback: true,
              frameBuilder: (context, image, frame, wasReady) {
                if (wasReady || frame != null) _shown = true;
                return AnimatedOpacity(
                  opacity: _shown ? 1 : 0,
                  // One that was ready is there at once; fading it in would look like a gap.
                  duration: fliesPast || loaded.asData == null
                      ? Duration.zero
                      : AppMotion.effective(context, AppMotion.medium),
                  curve: AppMotion.standard,
                  child: image,
                );
              },
              errorBuilder: (_, _, _) => icon,
            ),
    );
    return widget.borderRadius == BorderRadius.zero
        ? content
        : ClipRRect(borderRadius: widget.borderRadius, child: content);
  }
}
