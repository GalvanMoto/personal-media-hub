import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/daos/media_library_dao.dart';
import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/widgets/app_loading.dart';

/// Full-screen real photo viewer reading a safely downsampled native preview
/// from Android `content://` URIs, with pinch-to-zoom/pan, real EXIF inspection,
/// Drift favorites persistence, and Android Sharesheet.
class PhotoViewerScreen extends ConsumerStatefulWidget {
  const PhotoViewerScreen({required this.item, super.key});

  final IndexedMediaItem item;

  @override
  ConsumerState<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends ConsumerState<PhotoViewerScreen> {
  bool _chromeVisible = true;
  late bool _isFavorite;
  String? _previewPath;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.item.isFavorite;
    unawaited(_loadPreview());
  }

  Future<void> _loadPreview() async {
    final path = await ref.read(systemPlatformServiceProvider).getImagePreviewPath(
          contentUri: widget.item.file.contentUri,
          maxEdgePx: 1920,
        );
    if (mounted) {
      setState(() {
        _previewPath = path;
        _loading = false;
      });
    }
  }

  Future<void> _showExifSheet() async {
    final f = widget.item.file;
    final exif = await ref.read(systemPlatformServiceProvider).readImageExif(f.contentUri);
    if (exif != null) {
      unawaited(
        ref.read(mediaLibraryDaoProvider).saveImageExif(
              mediaFileId: f.id,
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
    await showModalBottomSheet<void>(
      context: context,
      builder: (_) => _ExifInfoSheet(item: widget.item, exif: exif),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.item.file;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => setState(() => _chromeVisible = !_chromeVisible),
        child: Stack(
          fit: StackFit.expand,
          children: [
            InteractiveViewer(
              minScale: 1.0,
              maxScale: 5.0,
              child: Center(
                child: _loading
                    ? const AppLoadingIndicator(label: 'Loading image…')
                    : _previewPath == null
                        ? const Icon(Icons.broken_image_outlined, size: 64, color: Colors.white54)
                        : Hero(
                            tag: 'photo-${f.id}',
                            child: Image.file(
                              File(_previewPath!),
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.broken_image_outlined,
                                size: 64,
                                color: Colors.white54,
                              ),
                            ),
                          ),
              ),
            ),
            if (_chromeVisible) ...[
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.62),
                  child: SafeArea(
                    bottom: false,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        Expanded(
                          child: Text(
                            f.displayName,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Image & EXIF details',
                          icon: const Icon(Icons.info_outline_rounded, color: Colors.white),
                          onPressed: () => unawaited(_showExifSheet()),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.62),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton(
                          tooltip: 'Favorite',
                          icon: Icon(
                            _isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                            color: Colors.white,
                          ),
                          onPressed: () async {
                            final next = await ref.read(mediaLibraryDaoProvider).toggleFavorite(f.id);
                            if (mounted) setState(() => _isFavorite = next);
                          },
                        ),
                        IconButton(
                          tooltip: 'Share',
                          icon: const Icon(Icons.share_outlined, color: Colors.white),
                          onPressed: () => unawaited(
                            ref.read(systemPlatformServiceProvider).shareContentUris(
                                  uris: [f.contentUri],
                                  mimeType: f.mimeType,
                                  title: f.displayName,
                                ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Open with',
                          icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
                          onPressed: () => unawaited(
                            ref.read(systemPlatformServiceProvider).openWithSystem(
                                  contentUri: f.contentUri,
                                  mimeType: f.mimeType,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExifInfoSheet extends StatelessWidget {
  const _ExifInfoSheet({required this.item, required this.exif});

  final IndexedMediaItem item;
  final ExifDataDto? exif;

  @override
  Widget build(BuildContext context) {
    final f = item.file;
    final tt = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(f.displayName, style: tt.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              _Row('Folder', item.relativePath ?? item.folderName),
              _Row('MIME type', f.mimeType),
              _Row('Dimensions', f.widthPx != null && f.heightPx != null ? '${f.widthPx} × ${f.heightPx} px' : 'Unknown'),
              _Row('Size', AppFormatters.formatBytes(f.sizeBytes)),
              if (exif?.cameraMake != null || exif?.cameraModel != null)
                _Row('Camera', '${exif?.cameraMake ?? ''} ${exif?.cameraModel ?? ''}'.trim()),
              if (exif?.aperture != null) _Row('Aperture', 'f/${exif!.aperture!.toStringAsFixed(1)}'),
              if (exif?.shutterSpeed != null) _Row('Shutter', exif!.shutterSpeed!),
              if (exif?.iso != null) _Row('ISO', '${exif!.iso}'),
              if (exif?.focalLengthMm != null)
                _Row('Focal length', '${exif!.focalLengthMm!.toStringAsFixed(1)} mm'),
              if (exif?.colorSpace != null) _Row('Color space', exif!.colorSpace!),
              if (exif?.gpsLatitude != null && exif?.gpsLongitude != null)
                _Row('GPS', '${exif!.gpsLatitude!.toStringAsFixed(5)}, ${exif!.gpsLongitude!.toStringAsFixed(5)}'),
              if (exif == null)
                const _Row('EXIF', 'No EXIF tags accessible for this file.'),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 104, child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          Expanded(child: Text(value, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
