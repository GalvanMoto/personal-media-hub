import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import 'glass.dart';

/// Measurements a page hands to its content so every screen adapts the same way.
@immutable
class PageLayout {
  const PageLayout({required this.width, required this.gutter});

  final double width;

  /// Space on each side. Grows on wide screens to keep rows a readable length.
  final double gutter;

  double get contentWidth => width - gutter * 2;
  EdgeInsets get padding => EdgeInsets.symmetric(horizontal: gutter);

  /// How many columns of at least [minWidth] fit.
  int columns(double minWidth, {int min = 1, int max = 8}) =>
      (contentWidth / minWidth).floor().clamp(min, max);

  Widget box(Widget child, {double top = 0, double bottom = 0}) => SliverPadding(
        padding: EdgeInsets.fromLTRB(gutter, top, gutter, bottom),
        sliver: SliverToBoxAdapter(child: child),
      );
}

/// A scrolling page: large title that shrinks into the bar as you scroll, content
/// that runs beneath the floating navigation, and side margins that suit the width.
class AppPage extends StatelessWidget {
  const AppPage({
    required this.title,
    required this.slivers,
    this.actions = const <Widget>[],
    this.subtitle,
    this.onBack,
    this.maxContentWidth,
    this.scrollKey,
    this.onNearEnd,
    this.floating,
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  /// Replaces the default back behaviour, e.g. to leave a folder.
  final VoidCallback? onBack;
  final double? maxContentWidth;
  final Key? scrollKey;

  /// Called while scrolling close to the end, to load the next batch.
  final VoidCallback? onNearEnd;

  /// Bar floating above the bottom edge, such as selection actions.
  final Widget? floating;
  final List<Widget> Function(BuildContext context, PageLayout layout) slivers;

  @override
  Widget build(BuildContext context) {
    final canGoBack = onBack != null || Navigator.of(context).canPop();
    return Scaffold(
      body: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final base = width >= 600 ? AppSpacing.xl : AppSpacing.md;
            final limit = maxContentWidth;
            final gutter = limit == null ? base : math.max(base, (width - limit) / 2);
            final layout = PageLayout(width: width, gutter: gutter);
            final media = MediaQuery.of(context);
            final bottomInset = media.padding.bottom;
            final titleScaler = media.textScaler.clamp(maxScaleFactor: 1.3);
            final tallEnough = constraints.maxHeight >= 480;
            final floatingBar = floating;

            return Stack(
              children: [
                NotificationListener<ScrollUpdateNotification>(
                  onNotification: (n) {
                    if (n.depth == 0 && n.metrics.extentAfter < math.max(1800, 4 * n.metrics.viewportDimension)) onNearEnd?.call();
                    return false;
                  },
                  child: CustomScrollView(
                  key: scrollKey,
                  // Short pages bounce too.
                  physics: const AlwaysScrollableScrollPhysics(),
                  // Pictures just outside the screen are ready before they are scrolled to.
                  cacheExtent: 600,
                  slivers: [
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _TitleBarDelegate(
                        title: title,
                        subtitle: subtitle,
                        actions: actions,
                        onBack: canGoBack
                            ? (onBack ?? () => Navigator.of(context).maybePop())
                            : null,
                        gutter: gutter,
                        topInset: media.padding.top,
                        textScaler: titleScaler,
                        large: tallEnough,
                      ),
                    ),
                    ...slivers(context, layout),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: bottomInset + AppSpacing.xl + (floatingBar == null ? 0 : 72),
                      ),
                    ),
                  ],
                  ),
                ),
                if (floatingBar != null)
                  Positioned(
                    left: base,
                    right: base,
                    bottom: bottomInset + AppSpacing.xs,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: floatingBar,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Rows in one column on a phone and side by side when there is room. Builds lazily.
class AdaptiveRows extends StatelessWidget {
  const AdaptiveRows({
    required this.layout,
    required this.itemCount,
    required this.itemBuilder,
    super.key,
  });

  /// Rows bleed this far into the margin so their text lines up with the title.
  static const double rowInset = AppSpacing.xs;

  final PageLayout layout;
  final int itemCount;
  final NullableIndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    final columns = layout.columns(360, max: 3);
    final padding = EdgeInsets.symmetric(horizontal: layout.gutter - rowInset);
    if (columns == 1) {
      return SliverPadding(
        padding: padding,
        sliver: SliverList.builder(itemCount: itemCount, itemBuilder: itemBuilder),
      );
    }
    final scaler = MediaQuery.textScalerOf(context);
    return SliverPadding(
      padding: padding,
      sliver: SliverGrid.builder(
        itemCount: itemCount,
        itemBuilder: itemBuilder,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: AppSpacing.md,
          mainAxisExtent: math.max(68, scaler.scale(44) + 22),
        ),
      ),
    );
  }
}

/// Blocks of cards: one under the other on a phone, two columns when there is room.
class AdaptiveColumns extends StatelessWidget {
  const AdaptiveColumns({
    required this.layout,
    required this.first,
    required this.second,
    super.key,
  });

  final PageLayout layout;
  final List<Widget> first;
  final List<Widget> second;

  static Widget _stack(List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            children[i],
          ],
        ],
      );

  @override
  Widget build(BuildContext context) {
    if (layout.contentWidth < AppSpacing.twoColumnBreakpoint) {
      return _stack([...first, ...second]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _stack(first)),
        const SizedBox(width: AppSpacing.xl),
        Expanded(child: _stack(second)),
      ],
    );
  }
}

/// Fills the space left on a page, for empty and error messages.
class PageMessage extends StatelessWidget {
  const PageMessage({required this.child, super.key});

  static const double _maxWidth = 408;

  final Widget child;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
        // Narrowed with padding, because the height is measured before a maximum width
        // applies and wrapped text would then need more room than it was given.
        builder: (context, constraints) => SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: math.max(0, (constraints.crossAxisExtent - _maxWidth) / 2),
              ),
              child: child,
            ),
          ),
        ),
      );
}

class _TitleBarDelegate extends SliverPersistentHeaderDelegate {
  const _TitleBarDelegate({
    required this.title,
    required this.subtitle,
    required this.actions,
    required this.onBack,
    required this.gutter,
    required this.topInset,
    required this.textScaler,
    required this.large,
  });

  static const double _barHeight = 56;

  /// How far the soft edge reaches below the bar.
  static const double _bleed = 22;

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final double gutter;
  final double topInset;
  final TextScaler textScaler;
  final bool large;

  double get _titleHeight => textScaler.scale(40) + 6;
  double get _subtitleHeight => subtitle == null ? 0 : textScaler.scale(20);

  @override
  double get minExtent => topInset + _barHeight;

  @override
  double get maxExtent =>
      minExtent + (large ? _titleHeight + _subtitleHeight + AppSpacing.sm : 0);

  // Actions close over page state, so always rebuild with the page.
  @override
  bool shouldRebuild(_TitleBarDelegate oldDelegate) => true;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final textTheme = Theme.of(context).textTheme;
    final range = maxExtent - minExtent;
    final t = range <= 0 ? 1.0 : (shrinkOffset / range).clamp(0.0, 1.0);
    final frost = range <= 0 ? (overlapsContent ? 1.0 : 0.0) : ((t - 0.6) / 0.4).clamp(0.0, 1.0);
    final back = onBack;
    final sub = subtitle;

    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        if (frost > 0)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: -_bleed,
            child: IgnorePointer(child: EdgeBlur(strength: frost)),
          ),
        Positioned(
          left: lerpDouble(gutter, gutter + (back == null ? 0 : 52), t),
          right: lerpDouble(gutter, gutter + actions.length * 48.0, t),
          top: lerpDouble(topInset + _barHeight, topInset, t),
          height: lerpDouble(_titleHeight, _barHeight, t),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: textScaler,
                style: TextStyle.lerp(textTheme.displaySmall, textTheme.titleLarge, t),
              ),
            ),
          ),
        ),
        if (sub != null && t < 0.5)
          Positioned(
            left: gutter,
            right: gutter,
            top: topInset + _barHeight + _titleHeight - shrinkOffset,
            height: _subtitleHeight,
            child: Opacity(
              opacity: 1 - t * 2,
              child: Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: textScaler,
                style: textTheme.bodyMedium,
              ),
            ),
          ),
        Positioned(
          left: gutter - 4,
          right: gutter - 4,
          top: topInset,
          height: _barHeight,
          child: Row(
            children: [
              if (back != null)
                RoundIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: back,
                ),
              const Spacer(),
              ...actions,
            ],
          ),
        ),
      ],
    );
  }
}
