import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'package:f2c/core/theme/app_tokens.dart';

/// A single horizontally scrolling row (chips, tags, small cards) that is
/// usable with a mouse, not just touch.
///
/// Flutter web does not drag-scroll with a mouse by default, and a mouse
/// wheel scrolls the page vertically, so a plain horizontal
/// `SingleChildScrollView` is effectively stuck on desktop. This widget:
///  * enables drag-to-scroll for mouse, trackpad, touch and stylus;
///  * shows left/right arrow buttons (over a fade) only when there is more
///    content in that direction; each click scrolls most of a viewport;
///  * re-evaluates the arrows when the content or viewport size changes.
class AppHorizontalScroller extends StatefulWidget {
  const AppHorizontalScroller({
    super.key,
    required this.children,
    this.spacing = AppSpacing.sm,
    this.height = 44,
    this.fadeColor = AppColors.background,
  });

  final List<Widget> children;
  final double spacing;
  final double height;

  /// Colour behind the row; the edge fades blend into it.
  final Color fadeColor;

  @override
  State<AppHorizontalScroller> createState() => _AppHorizontalScrollerState();
}

class _AppHorizontalScrollerState extends State<AppHorizontalScroller> {
  final ScrollController _controller = ScrollController();
  bool _canScrollBack = false;
  bool _canScrollForward = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_updateArrows);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateArrows());
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_updateArrows)
      ..dispose();
    super.dispose();
  }

  void _updateArrows() {
    if (!mounted || !_controller.hasClients) return;
    final position = _controller.position;
    if (!position.hasContentDimensions) return;
    final back = position.pixels > 1;
    final forward = position.pixels < position.maxScrollExtent - 1;
    if (back != _canScrollBack || forward != _canScrollForward) {
      setState(() {
        _canScrollBack = back;
        _canScrollForward = forward;
      });
    }
  }

  void _scrollBy(int direction) {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final target = (position.pixels + direction * position.viewportDimension * 0.8)
        .clamp(0.0, position.maxScrollExtent);
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final row = <Widget>[];
    for (var i = 0; i < widget.children.length; i++) {
      if (i > 0) row.add(SizedBox(width: widget.spacing));
      row.add(widget.children[i]);
    }

    return SizedBox(
      height: widget.height,
      child: NotificationListener<ScrollMetricsNotification>(
        // Fires when the content width changes (e.g. chips filtered) or the
        // viewport resizes, neither of which moves the scroll offset.
        onNotification: (_) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _updateArrows());
          return false;
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: PointerDeviceKind.values.toSet(),
                  scrollbars: false,
                ),
                child: SingleChildScrollView(
                  controller: _controller,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: row,
                  ),
                ),
              ),
            ),
            if (_canScrollBack)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: _ScrollArrow(
                  icon: Icons.chevron_left,
                  tooltip: 'Scroll left',
                  fadeColor: widget.fadeColor,
                  alignment: Alignment.centerLeft,
                  onPressed: () => _scrollBy(-1),
                ),
              ),
            if (_canScrollForward)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: _ScrollArrow(
                  icon: Icons.chevron_right,
                  tooltip: 'Scroll right',
                  fadeColor: widget.fadeColor,
                  alignment: Alignment.centerRight,
                  onPressed: () => _scrollBy(1),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ScrollArrow extends StatelessWidget {
  const _ScrollArrow({
    required this.icon,
    required this.tooltip,
    required this.fadeColor,
    required this.alignment,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Color fadeColor;
  final Alignment alignment;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isLeft = alignment == Alignment.centerLeft;
    final button = Material(
        color: AppColors.surface,
        shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
        elevation: 1,
        shadowColor: const Color(0x33101828),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Tooltip(
            message: tooltip,
            child: SizedBox(
              width: 32,
              height: 32,
              child: Icon(icon, size: 20, color: AppColors.textSecondary),
            ),
          ),
        ),
    );

    return SizedBox(
      width: 56,
      child: Stack(
        children: [
          // The fade is decorative: let taps reach the chips beneath it.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: isLeft ? Alignment.centerLeft : Alignment.centerRight,
                    end: isLeft ? Alignment.centerRight : Alignment.centerLeft,
                    colors: [
                      fadeColor,
                      fadeColor.withValues(alpha: 0.85),
                      fadeColor.withValues(alpha: 0),
                    ],
                    stops: const [0, 0.55, 1],
                  ),
                ),
              ),
            ),
          ),
          Align(alignment: alignment, child: button),
        ],
      ),
    );
  }
}
