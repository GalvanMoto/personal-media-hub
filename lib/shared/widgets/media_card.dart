import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

/// Base interactive card providing crisp border, subtle press feedback,
/// and reduced-motion compliance.
class MediaCard extends StatefulWidget {
  const MediaCard({
    required this.child,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.padding = EdgeInsets.zero,
    this.borderRadius = AppSpacing.borderRadiusLg,
    this.animationsEnabled = true,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final bool animationsEnabled;

  @override
  State<MediaCard> createState() => _MediaCardState();
}

class _MediaCardState extends State<MediaCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final interactive = widget.onTap != null || widget.onLongPress != null;
    final duration = AppMotion.effective(
      context,
      AppMotion.fast,
      animationsEnabled: widget.animationsEnabled,
    );

    final borderColor = widget.selected
        ? surfaces.accent
        : surfaces.borderSubtle;

    return AnimatedScale(
      scale: interactive && _pressed ? 0.98 : 1.0,
      duration: duration,
      curve: AppMotion.standard,
      child: Material(
        color: widget.selected ? surfaces.accentContainer : surfaces.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: widget.borderRadius,
          side: BorderSide(color: borderColor, width: widget.selected ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onHighlightChanged: interactive ? _setPressed : null,
          child: Padding(
            padding: widget.padding,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
