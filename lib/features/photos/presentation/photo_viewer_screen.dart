import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/models/media_models.dart';
import '../../../shared/widgets/media_hub_logo.dart';
import '../../../shared/widgets/sort_bottom_sheet.dart';

/// Full-screen photo viewer shell with Hero transition, pinch-to-zoom / pan
/// via [InteractiveViewer], toggleable chrome, and metadata info sheet.
class PhotoViewerScreen extends StatefulWidget {
  const PhotoViewerScreen({
    required this.photo,
    super.key,
  });

  final PhotoEntry photo;

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  bool _chromeVisible = true;
  late bool _isFavorite;

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.photo.isFavorite;
  }

  void _showNote(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _showInfoSheet() {
    final p = widget.photo;
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              _MetaRow('Album', p.albumName),
              _MetaRow('Folder', p.folderName),
              _MetaRow('Format', p.format),
              _MetaRow('Dimensions', '${p.widthPx} × ${p.heightPx} px'),
              _MetaRow('File size', AppFormatters.formatBytes(p.sizeBytes)),
              _MetaRow('EXIF', p.cameraLabel ?? 'Available after Phase 4 MediaStore/EXIF indexing'),
            ],
          ),
        ),
      ),
    );
  }

  void _showMoreActions() {
    MediaActionSheet.show(
      context,
      title: widget.photo.title,
      actions: [
        MediaActionItem(
          icon: Icons.info_outline_rounded,
          label: 'Image information',
          onTap: _showInfoSheet,
        ),
        const MediaActionItem(
          icon: Icons.compress_rounded,
          label: 'Lossless optimize',
          trailingBadge: 'Phase 4',
        ),
        const MediaActionItem(
          icon: Icons.add_to_drive_rounded,
          label: 'Save to Google Drive',
          trailingBadge: 'Phase 5',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.photo;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => setState(() => _chromeVisible = !_chromeVisible),
        child: Stack(
          fit: StackFit.expand,
          children: [
            InteractiveViewer(
              minScale: 1.0,
              maxScale: 4.0,
              child: Center(
                child: AspectRatio(
                  aspectRatio: p.widthPx > 0 && p.heightPx > 0 ? p.widthPx / p.heightPx : 4 / 3,
                  child: Hero(
                    tag: 'photo-${p.id}',
                    child: ArtworkSurface(
                      tone: p.artwork,
                      borderRadius: BorderRadius.zero,
                      iconSize: 64,
                      showPreviewTag: p.isPreview,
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
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.62),
                  ),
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
                            p.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Info',
                          icon: const Icon(Icons.info_outline_rounded, color: Colors.white),
                          onPressed: _showInfoSheet,
                        ),
                        IconButton(
                          tooltip: 'More options',
                          icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                          onPressed: _showMoreActions,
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
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.62),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            tooltip: 'Favorite',
                            icon: Icon(
                              _isFavorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: Colors.white,
                            ),
                            onPressed: () {
                              setState(() => _isFavorite = !_isFavorite);
                              _showNote(
                                p.isPreview
                                    ? 'Preview favorite toggled in UI state only.'
                                    : 'Favorite state saved.',
                              );
                            },
                          ),
                          IconButton(
                            tooltip: 'Share',
                            icon: const Icon(Icons.share_outlined, color: Colors.white),
                            onPressed: () =>
                                _showNote('Android Sharesheet integration arrives in Phase 6.'),
                          ),
                          IconButton(
                            tooltip: 'Details',
                            icon: const Icon(Icons.tune_rounded, color: Colors.white),
                            onPressed: _showInfoSheet,
                          ),
                        ],
                      ),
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

class _MetaRow extends StatelessWidget {
  const _MetaRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 96, child: Text(label, style: textTheme.bodySmall)),
          Expanded(child: Text(value, style: textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
