import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/media_actions.dart';
import '../../../shared/widgets/action_sheets.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/glass.dart';

/// The photos to page through and the one to start on.
@immutable
class PhotoViewerArgs {
  const PhotoViewerArgs({required this.items, required this.index, required this.heroPrefix});

  final List<MediaFileRow> items;
  final int index;

  /// Names the screen the photo was opened from, so it flies back to the right place.
  final String heroPrefix;
}

/// Full-screen photos: swipe between them, pinch or double-tap to zoom, tap to hide
/// the controls.
class PhotoViewerScreen extends ConsumerStatefulWidget {
  const PhotoViewerScreen({required this.args, super.key});

  final PhotoViewerArgs args;

  @override
  ConsumerState<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends ConsumerState<PhotoViewerScreen> {
  late final List<MediaFileRow> _items = [...widget.args.items];
  late int _index = widget.args.index.clamp(0, _items.length - 1);
  late final PageController _pages = PageController(initialPage: _index);
  bool _showControls = true;
  bool _zoomed = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final file = _items[_index];
    final deleted = await deleteMedia(
      context,
      ref,
      uris: [file.contentUri],
      singular: 'photo',
      plural: 'photos',
    );
    if (!deleted || !mounted) return;
    if (_items.length == 1) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _items.removeAt(_index);
      _index = _index.clamp(0, _items.length - 1);
      _zoomed = false;
    });
  }

  Future<void> _showDetails() async {
    final file = _items[_index];
    final dao = ref.read(mediaLibraryDaoProvider);
    final platform = ref.read(systemPlatformServiceProvider);
    final folderId = file.folderId;
    final folder = folderId == null ? null : await dao.folderById(folderId);
    ExifDataDto? exif;
    try {
      exif = await platform.readImageExif(file.contentUri);
    } on PlatformException {
      // The rest of the details are still worth showing.
    }
    if (exif != null) {
      unawaited(
        dao.saveImageExif(
          mediaFileId: file.id,
          cameraMake: exif.cameraMake,
          cameraModel: exif.cameraModel,
          takenAtMs: exif.takenAtMs,
          iso: exif.iso,
          aperture: exif.aperture,
          shutterSpeed: exif.shutterSpeed,
          focalLengthMm: exif.focalLengthMm,
          colorSpace: exif.colorSpace,
          gpsLatitude: exif.gpsLatitude,
          gpsLongitude: exif.gpsLongitude,
        ),
      );
    }
    if (!mounted) return;

    final takenAt = DateTime.fromMillisecondsSinceEpoch(exif?.takenAtMs ?? file.dateModifiedMs);
    final camera = [exif?.cameraMake, exif?.cameraModel].nonNulls.join(' ').trim();
    final latitude = exif?.gpsLatitude;
    final longitude = exif?.gpsLongitude;
    final details = <(String, String)>[
      (exif?.takenAtMs == null ? 'Last changed' : 'Taken', _when(takenAt)),
      if (folder != null) ('Folder', folder.relativePath ?? folder.displayName),
      ('Size', AppFormatters.formatBytes(file.sizeBytes)),
      if (file.widthPx != null && file.heightPx != null)
        ('Dimensions', '${file.widthPx} × ${file.heightPx}'),
      if (camera.isNotEmpty) ('Camera', camera),
      if (exif?.aperture case final double v) ('Aperture', 'f/${v.toStringAsFixed(1)}'),
      if (exif?.shutterSpeed case final String v) ('Shutter speed', v),
      if (exif?.iso case final int v) ('ISO', '$v'),
      if (exif?.focalLengthMm case final double v) ('Focal length', '${v.toStringAsFixed(1)} mm'),
      if (latitude != null && longitude != null)
        ('Location', '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}'),
    ];
    await showAppSheet<void>(
      context,
      title: file.displayName,
      children: (_) => [
        for (final (label, value) in details)
          AppRow(
            title: label,
            value: value,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 6),
          ),
      ],
    );
  }

  static String _when(DateTime date) {
    final text = AppFormatters.formatWhen(date, DateTime.now());
    return text[0].toUpperCase() + text.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final file = _items[_index];
    final isFavorite = ref.watch(isFavoriteProvider(file.id)).asData?.value ?? false;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pages,
              physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
              itemCount: _items.length,
              onPageChanged: (i) => setState(() {
                _index = i;
                _zoomed = false;
              }),
              itemBuilder: (_, i) => _ZoomablePhoto(
                key: ValueKey<String>(_items[i].id),
                file: _items[i],
                heroTag: i == _index ? '${widget.args.heroPrefix}-${_items[i].id}' : null,
                onTap: () => setState(() => _showControls = !_showControls),
                onZoomChanged: (zoomed) {
                  if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
                },
              ),
            ),
            IgnorePointer(
              ignoring: !_showControls,
              child: AnimatedOpacity(
                opacity: _showControls ? 1 : 0,
                duration: AppMotion.effective(context, AppMotion.fast),
                child: SafeArea(
                  minimum: const EdgeInsets.all(AppSpacing.sm),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          _GlassButton(
                            icon: Icons.arrow_back_rounded,
                            tooltip: 'Back',
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          const Spacer(),
                          if (_items.length > 1)
                            GlassSurface(
                              color: const Color(0x99202020),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                child: Text(
                                  '${_index + 1} of ${_items.length}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium!
                                      .copyWith(color: Colors.white),
                                ),
                              ),
                            ),
                          const Spacer(),
                          _GlassButton(
                            icon: Icons.info_outline_rounded,
                            tooltip: 'Details',
                            onPressed: () => unawaited(_showDetails()),
                          ),
                        ],
                      ),
                      const Spacer(),
                      GlassSurface(
                        color: const Color(0x99202020),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _action(
                                isFavorite
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                isFavorite ? 'Remove from favorites' : 'Add to favorites',
                                () => ref.read(mediaLibraryDaoProvider).toggleFavorite(file.id),
                              ),
                              _action(
                                Icons.share_outlined,
                                'Share',
                                () => shareMedia(
                                  context,
                                  ref,
                                  uris: [file.contentUri],
                                  mimeType: file.mimeType,
                                ),
                              ),
                              _action(
                                Icons.open_in_new_rounded,
                                'Open in another app',
                                () => openInAnotherApp(
                                  context,
                                  ref,
                                  contentUri: file.contentUri,
                                  mimeType: file.mimeType,
                                ),
                              ),
                              _action(Icons.delete_outline_rounded, 'Delete', _delete),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _action(IconData icon, String tooltip, Future<void> Function() onPressed) => IconButton(
        tooltip: tooltip,
        constraints: const BoxConstraints(minWidth: 60, minHeight: 48),
        color: Colors.white,
        icon: Icon(icon),
        onPressed: () => unawaited(onPressed()),
      );
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => GlassSurface(
        color: const Color(0x99202020),
        child: IconButton(
          tooltip: tooltip,
          color: Colors.white,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          icon: Icon(icon),
          onPressed: onPressed,
        ),
      );
}

/// One photo. The thumbnail shows at once; the sharp version replaces it when ready.
class _ZoomablePhoto extends ConsumerStatefulWidget {
  const _ZoomablePhoto({
    required this.file,
    required this.heroTag,
    required this.onTap,
    required this.onZoomChanged,
    super.key,
  });

  final MediaFileRow file;
  final String? heroTag;
  final VoidCallback onTap;
  final ValueChanged<bool> onZoomChanged;

  @override
  ConsumerState<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends ConsumerState<_ZoomablePhoto> {
  final TransformationController _transform = TransformationController();
  TapDownDetails? _doubleTap;
  String? _sharpPath;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_reportZoom);
    unawaited(_load());
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _reportZoom() => widget.onZoomChanged(_transform.value.getMaxScaleOnAxis() > 1.01);

  Future<void> _load() async {
    String? path;
    try {
      path = await ref
          .read(systemPlatformServiceProvider)
          .getImagePreviewPath(contentUri: widget.file.contentUri);
    } on PlatformException {
      // Falls through to the message below.
    }
    if (mounted) {
      setState(() {
        _sharpPath = path;
        _finished = true;
      });
    }
  }

  void _toggleZoom() {
    if (_transform.value.getMaxScaleOnAxis() > 1.01) {
      _transform.value = Matrix4.identity();
      return;
    }
    final at = _doubleTap?.localPosition ?? Offset.zero;
    const scale = 2.5;
    _transform.value = Matrix4.identity()
      ..translateByDouble(-at.dx * (scale - 1), -at.dy * (scale - 1), 0, 1)
      ..scaleByDouble(scale, scale, scale, 1);
  }

  @override
  Widget build(BuildContext context) {
    final edge = ref.watch(appPreferencesProvider).asData?.value.thumbnailEdgePx ?? 320;
    final thumbnail = ref
        .watch(
          thumbnailPathProvider(
            ThumbnailRequest(
              contentUri: widget.file.contentUri,
              mediaType: 'image',
              edgePx: edge,
            ),
          ),
        )
        .asData
        ?.value;
    final path = _sharpPath ?? thumbnail;
    final tag = widget.heroTag;

    Widget content;
    if (path != null && path.isNotEmpty) {
      content = Image.file(
        File(path),
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        semanticLabel: widget.file.displayName,
        errorBuilder: (_, _, _) => const _Unreadable(),
      );
    } else if (_finished) {
      content = const _Unreadable();
    } else {
      content = const AppLoadingIndicator();
    }

    return GestureDetector(
      onTap: widget.onTap,
      onDoubleTapDown: (d) => _doubleTap = d,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        transformationController: _transform,
        maxScale: 6,
        child: SizedBox.expand(child: tag == null ? content : Hero(tag: tag, child: content)),
      ),
    );
  }
}

class _Unreadable extends StatelessWidget {
  const _Unreadable();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.broken_image_outlined, size: 48, color: Colors.white70),
            const SizedBox(height: AppSpacing.sm),
            Text(
              "This photo can't be shown. Try opening it in another app.",
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: Colors.white70),
            ),
          ],
        ),
      );
}
