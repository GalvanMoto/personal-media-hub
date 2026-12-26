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

/// Reusable skeleton presets for library loading states.
class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({
    this.itemCount = 4,
    this.isGrid = false,
    super.key,
  });

  final int itemCount;
  final bool isGrid;

  @override
  Widget build(BuildContext context) {
    if (isGrid) {
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: AppSpacing.horizontalPadding,
        itemCount: itemCount,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: AppSpacing.sm,
          crossAxisSpacing: AppSpacing.sm,
          childAspectRatio: 1.05,
        ),
        itemBuilder: (_, _) => const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: AppSkeletonBox(height: double.infinity)),
            SizedBox(height: AppSpacing.xs),
            AppSkeletonBox(width: 120, height: 12),
            SizedBox(height: 6),
            AppSkeletonBox(width: 72, height: 10),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: AppSpacing.horizontalPadding,
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, _) => const Row(
        children: [
          AppSkeletonBox(width: 52, height: 52),
          SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeletonBox(width: 180, height: 13),
                SizedBox(height: 8),
                AppSkeletonBox(width: 110, height: 10),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
