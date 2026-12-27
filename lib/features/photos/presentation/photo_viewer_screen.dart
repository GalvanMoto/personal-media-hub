import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/router/app_routes.dart';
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
  const PhotoViewerArgs({
    required this.items,
    required this.index,
    required this.heroPrefix,
    this.all,
  });

  final List<MediaFileRow> items;

  /// Every photo, when [items] holds only those the gallery had loaded so far.
  final Future<List<MediaFileRow>>? all;
  final int index;

  /// Names the screen the photo was opened from, so it flies back to the right place.
  final String heroPrefix;
}

/// Moves a zoomed photo back so that no empty space shows beside it: it fills the screen
/// where it is large enough and is centered where it is not. [aspect] is width by height.
@visibleForTesting
Matrix4 keepPhotoInView(Matrix4 transform, Size screen, double aspect) {
  if (screen.isEmpty || !aspect.isFinite || aspect <= 0) return transform;
  final scale = transform.getMaxScaleOnAxis();
  final photo = applyBoxFit(BoxFit.contain, Size(aspect, 1), screen).destination;

  double along(double moved, double available, double length) {
    final margin = (available - length) / 2 * scale;
    final shown = length * scale;
    final start = shown <= available
        ? (available - shown) / 2
        : (moved + margin).clamp(available - shown, 0.0);
    return start - margin;
  }

  final x = along(transform.storage[12], screen.width, photo.width);
  final y = along(transform.storage[13], screen.height, photo.height);
  if ((x - transform.storage[12]).abs() < 0.01 && (y - transform.storage[13]).abs() < 0.01) {
    return transform;
  }
  return transform.clone()
    ..setEntry(0, 3, x)
    ..setEntry(1, 3, y);
}

/// Whether photos that can glow do so. On again when the app is next opened.
final hdrPhotosProvider = NotifierProvider<HdrPhotos, bool>(HdrPhotos.new);

class HdrPhotos extends Notifier<bool> {
  @override
  bool build() => true;

  void toggle() => state = !state;
}

/// Full-screen photos: swipe between them, pinch or double-tap to zoom, tap for nothing
/// but the photo, pull down to go back and up for its details.
class PhotoViewerScreen extends ConsumerStatefulWidget {
  const PhotoViewerScreen({required this.args, super.key});

  final PhotoViewerArgs args;

  @override
  ConsumerState<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends ConsumerState<PhotoViewerScreen>
    with SingleTickerProviderStateMixin {
  late final List<MediaFileRow> _items = [...widget.args.items];
  late int _index = widget.args.index.clamp(0, _items.length - 1);
  late final PageController _pages = PageController(initialPage: _index);
  bool _showControls = true;
  bool _zoomed = false;

  /// Two fingers are down. Paging waits, or it would often win over the pinch.
  bool _pinching = false;
  int _fingers = 0;

  /// How far the photo has been pulled towards closing.
  late final AnimationController _pull = AnimationController.unbounded(vsync: this, value: 0);

  final Set<String> _deleted = <String>{};

  /// Photos found to have HDR.
  final Set<String> _hdr = <String>{};

  @override
  void initState() {
    super.initState();
    unawaited(_loadAll());
  }

  /// The gallery loads in parts, but swiping goes on to the very last photo.
  Future<void> _loadAll() async {
    final List<MediaFileRow>? all;
    try {
      all = await widget.args.all;
    } on Exception {
      return; // The photos the gallery had are still there.
    }
    if (all == null || !mounted) return;
    final left = [for (final f in all) if (!_deleted.contains(f.id)) f];
    // Something new came in meanwhile and moved every photo along: keep what is here.
    if (_index >= left.length || left[_index].id != _items[_index].id) return;
    setState(() {
      _items
        ..clear()
        ..addAll(left);
    });
  }

  @override
  void dispose() {
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    _pull.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        _showControls ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
      ),
    );
  }

  void _countFinger(int change) {
    _fingers = math.max(0, _fingers + change);
    final page = _pages.hasClients ? _pages.page ?? 0 : 0;
    // A swipe already on its way to the next photo is left to finish.
    if (_fingers > 1 && !_pinching && (page - page.round()).abs() < 0.01) {
      setState(() => _pinching = true);
    } else if (_fingers == 0 && _pinching) {
      setState(() => _pinching = false);
    }
  }

  void _pullEnd(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    if (_pull.value > 110 || (_pull.value > 10 && speed > 700)) {
      Navigator.of(context).pop();
      return;
    }
    if (_pull.value <= 0 && speed < -700) unawaited(_showDetails());
    if (MediaQuery.disableAnimationsOf(context)) {
      _pull.value = 0;
    } else {
      _pull.animateWith(SpringSimulation(AppMotion.settle, _pull.value, 0, speed));
    }
  }

  void _step(int by) {
    final next = _index + by;
    if (next < 0 || next >= _items.length) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(next);
    } else {
      unawaited(
        _pages.animateToPage(next, duration: AppMotion.medium, curve: AppMotion.standard),
      );
    }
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
    _deleted.add(file.id);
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
            Listener(
              onPointerDown: (_) => _countFinger(1),
              onPointerUp: (_) => _countFinger(-1),
              onPointerCancel: (_) => _countFinger(-1),
              child: GestureDetector(
                onVerticalDragStart: _zoomed || _pinching ? null : (_) => _pull.stop(),
                onVerticalDragUpdate: _zoomed || _pinching
                    ? null
                    : (d) => _pull.value = math.max(0, _pull.value + d.delta.dy),
                onVerticalDragEnd: _zoomed || _pinching ? null : _pullEnd,
                child: AnimatedBuilder(
                  animation: _pull,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, _pull.value),
                    child: Transform.scale(
                      scale: (1 - _pull.value / 1400).clamp(0.7, 1.0),
                      child: child,
                    ),
                  ),
                  child: PageView.builder(
                    controller: _pages,
                    // The photos beside this one are loaded before they are swiped to.
                    allowImplicitScrolling: true,
                    physics: _zoomed || _pinching ? const NeverScrollableScrollPhysics() : null,
                    itemCount: _items.length,
                    onPageChanged: (i) => setState(() {
                      _index = i;
                      _zoomed = false;
                    }),
                    itemBuilder: (_, i) => _ZoomablePhoto(
                      key: ValueKey<String>(_items[i].id),
                      file: _items[i],
                      heroTag: i == _index ? '${widget.args.heroPrefix}-${_items[i].id}' : null,
                      onTap: _toggleControls,
                      onEdgeSwipe: _step,
                      onHdr: () => setState(() => _hdr.add(_items[i].id)),
                      onZoomChanged: (zoomed) {
                        if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
                      },
                    ),
                  ),
                ),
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
                          if (_hdr.contains(file.id)) ...[
                            _GlassButton(
                              icon: ref.watch(hdrPhotosProvider)
                                  ? Icons.hdr_on_rounded
                                  : Icons.hdr_off_rounded,
                              tooltip: ref.watch(hdrPhotosProvider)
                                  ? 'HDR is on'
                                  : 'HDR is off',
                              onPressed: ref.read(hdrPhotosProvider.notifier).toggle,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                          ],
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
                                Icons.tune_rounded,
                                'Edit',
                                () async {
                                  await context.push(AppRoutes.photoEditor, extra: file);
                                },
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
        constraints: const BoxConstraints(minWidth: 52, minHeight: 48),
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
    required this.onEdgeSwipe,
    required this.onHdr,
    super.key,
  });

  final MediaFileRow file;
  final String? heroTag;
  final VoidCallback onTap;
  final ValueChanged<bool> onZoomChanged;

  /// Swiped on while already at the side of a zoomed photo: -1 for back, 1 for next.
  final ValueChanged<int> onEdgeSwipe;

  /// The photo turned out to have HDR.
  final VoidCallback onHdr;

  @override
  ConsumerState<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends ConsumerState<_ZoomablePhoto>
    with SingleTickerProviderStateMixin {
  static const int _previewEdge = 1920;
  static const int _detailEdge = 4096;

  final TransformationController _transform = TransformationController();
  late final AnimationController _animation;
  late final CurvedAnimation _curve;
  Matrix4Tween _target = Matrix4Tween();

  Offset _doubleTapAt = Offset.zero;
  bool _atLeft = false;
  bool _atRight = false;
  String? _sharpPath;
  bool _finished = false;
  bool _detailAsked = false;
  bool _hdr = false;
  Timer? _hdrLater;

  bool get _current => widget.heroTag != null;
  double get _scale => _transform.value.getMaxScaleOnAxis();

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(vsync: this, duration: AppMotion.medium)
      ..addListener(() => _transform.value = _target.evaluate(_curve));
    _curve = CurvedAnimation(parent: _animation, curve: AppMotion.standard);
    _transform.addListener(_zoomChanged);
    unawaited(_load(_previewEdge));
    if (_current) _findHdr();
  }

  /// Waits for the swipe to end, so photos flown past cost nothing.
  void _findHdr() {
    _hdrLater?.cancel();
    if (_hdr) return;
    _hdrLater = Timer(const Duration(milliseconds: 250), () async {
      final bool hdr;
      try {
        hdr = await ref.read(systemPlatformServiceProvider).isHdrPhoto(widget.file.contentUri);
      } on PlatformException {
        return; // The normal photo is there.
      }
      if (!hdr || !mounted) return;
      setState(() => _hdr = true);
      widget.onHdr();
    });
  }

  @override
  void didUpdateWidget(_ZoomablePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Swiped away: next time it starts whole again.
    if (oldWidget.heroTag != null && !_current) {
      _animation.stop();
      _transform.value = Matrix4.identity();
      _hdrLater?.cancel();
    } else if (oldWidget.heroTag == null && _current) {
      _findHdr();
    }
  }

  @override
  void dispose() {
    _hdrLater?.cancel();
    _curve.dispose();
    _animation.dispose();
    _transform.dispose();
    // Full-size photos are by far the largest thing in memory, so they go at once.
    final path = _sharpPath;
    if (path != null) unawaited(FileImage(File(path)).evict());
    super.dispose();
  }

  double get _aspect {
    final width = widget.file.widthPx ?? 0;
    final height = widget.file.heightPx ?? 0;
    return width > 0 && height > 0 ? width / height : 0;
  }

  /// Where the photo starts and ends sideways, on a screen [screen] wide.
  (double, double) _sides(Size screen) {
    final width = _aspect > 0
        ? applyBoxFit(BoxFit.contain, Size(_aspect, 1), screen).destination.width
        : screen.width;
    final start = _transform.value.storage[12] + (screen.width - width) / 2 * _scale;
    return (start, start + width * _scale);
  }

  void _zoomChanged() {
    if (_scale > 1.01) {
      final kept = keepPhotoInView(_transform.value, context.size ?? Size.zero, _aspect);
      if (!identical(kept, _transform.value)) {
        _transform.value = kept; // Comes back here, with nothing left to move.
        return;
      }
    }
    if (!_current) return;
    widget.onZoomChanged(_scale > 1.01);
    final longest = math.max(widget.file.widthPx ?? 0, widget.file.heightPx ?? 0);
    if (_scale > 1.8 && !_detailAsked && longest > _previewEdge) {
      _detailAsked = true;
      unawaited(_load(_detailEdge));
    }
  }

  Future<void> _load(int edge) async {
    String? path;
    try {
      path = await ref
          .read(systemPlatformServiceProvider)
          .getImagePreviewPath(contentUri: widget.file.contentUri, maxEdgePx: edge);
    } on PlatformException {
      // Falls through to what is already shown, or the message below.
    }
    if (!mounted) return;
    final old = _sharpPath;
    // The larger version can be ready first.
    if (edge == _previewEdge && old != null) return;
    setState(() {
      _sharpPath = path ?? old;
      _finished = true;
    });
    if (old != null && path != null && old != path) unawaited(FileImage(File(old)).evict());
  }

  void _toggleZoom() {
    final Matrix4 to;
    if (_scale > 1.01) {
      to = Matrix4.identity();
    } else {
      const scale = 2.5;
      to = Matrix4.identity()
        ..translateByDouble(
          -_doubleTapAt.dx * (scale - 1),
          -_doubleTapAt.dy * (scale - 1),
          0,
          1,
        )
        ..scaleByDouble(scale, scale, scale, 1);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _transform.value = to;
      return;
    }
    _target = Matrix4Tween(begin: _transform.value, end: to);
    unawaited(_animation.forward(from: 0));
  }

  void _touched(ScaleStartDetails details) {
    _animation.stop();
    final screen = context.size ?? Size.zero;
    final (left, right) = _sides(screen);
    _atLeft = left > -1;
    _atRight = right < screen.width + 1;
  }

  void _released(ScaleEndDetails details) {
    final speed = details.velocity.pixelsPerSecond;
    if (_scale <= 1.01 || speed.dx.abs() < 700 || speed.dx.abs() < speed.dy.abs() * 2) return;
    if (speed.dx > 0 && _atLeft) widget.onEdgeSwipe(-1);
    if (speed.dx < 0 && _atRight) widget.onEdgeSwipe(1);
  }

  /// Only while this page stands still on top: Android's view cannot take part in the
  /// flight back to the gallery, and the editor compares colours in normal light.
  Widget _glow(BuildContext context) {
    final route = ModalRoute.of(context);
    final coming = route?.animation, covered = route?.secondaryAnimation;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([coming, covered]),
        builder: (context, child) =>
            (coming?.isCompleted ?? true) && (covered?.isDismissed ?? true)
                ? child!
                : const SizedBox.shrink(),
        child: ref.read(systemPlatformServiceProvider).hdrPhoto(widget.file.contentUri),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Whatever size the gallery had is on screen at once.
    final shown = ref.read(shownThumbnailsProvider).pathFor(widget.file.contentUri);
    final thumbnail = _sharpPath != null || shown != null
        ? shown
        : ref
            .watch(
              thumbnailPathProvider(
                ThumbnailRequest(contentUri: widget.file.contentUri, mediaType: 'image'),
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
        filterQuality: FilterQuality.medium,
        semanticLabel: widget.file.displayName,
        errorBuilder: (_, _, _) =>
            _finished ? const _Unreadable() : const AppLoadingIndicator(),
      );
    } else if (_finished) {
      content = const _Unreadable();
    } else {
      content = const AppLoadingIndicator();
    }

    return GestureDetector(
      onTap: widget.onTap,
      onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        transformationController: _transform,
        maxScale: 8,
        onInteractionStart: _touched,
        onInteractionEnd: _released,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (tag == null) content else Hero(tag: tag, child: content),
            if (_hdr && _current && ref.watch(hdrPhotosProvider)) _glow(context),
          ],
        ),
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
