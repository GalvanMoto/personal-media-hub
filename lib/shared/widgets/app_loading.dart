import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

/// Restrained circular loading indicator with optional contextual label.
class AppLoadingIndicator extends StatelessWidget {
  const AppLoadingIndicator({
    this.label,
    this.size = 24,
    super.key,
  });

  final String? label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: surfaces.accent,
            ),
          ),
          if (label != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              label!,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}

/// Static low-contrast skeleton block (avoids battery-draining shimmer loops).
class AppSkeletonBox extends StatelessWidget {
  const AppSkeletonBox({
    this.width = double.infinity,
    required this.height,
    this.borderRadius = AppSpacing.borderRadiusMd,
    super.key,
  });

  final double width;
  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.surfaces.surfaceHigh,
        borderRadius: borderRadius,
      ),
    );
  }
}

/// Placeholder rows or tiles shown while a list loads.
class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({this.itemCount = 6, this.gridColumns, super.key});

  final int itemCount;

  /// Tiles in this many columns instead of rows.
  final int? gridColumns;

  @override
  Widget build(BuildContext context) {
    final columns = gridColumns;
    if (columns != null) {
      return GridView.builder(
        shrinkWrap: true,
        primary: false,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: itemCount,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: AppSpacing.sm,
          crossAxisSpacing: AppSpacing.sm,
          childAspectRatio: 1.3,
        ),
        itemBuilder: (_, _) => const AppSkeletonBox(height: double.infinity),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < itemCount; i++)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                AppSkeletonBox(width: 48, height: 48),
                SizedBox(width: 14),
                Expanded(child: AppSkeletonBox(height: 34)),
              ],
            ),
          ),
      ],
    );
  }
}
