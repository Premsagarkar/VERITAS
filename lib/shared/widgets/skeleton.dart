import 'package:flutter/material.dart';
import 'package:veritas/core/theme/theme_extensions.dart';

/// A sleek shimmer skeleton loading placeholder widget.
class Skeleton extends StatefulWidget {
  final double width;
  final double height;
  final double? borderRadius;
  final ShapeBorder? shapeBorder;

  const Skeleton({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius,
    this.shapeBorder,
  });

  const Skeleton.circle({
    super.key,
    required double size,
  })  : width = size,
        height = size,
        borderRadius = size / 2,
        shapeBorder = const CircleBorder();

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disable = MediaQuery.of(context).disableAnimations;
    if (disable) {
      if (_controller.isAnimating) _controller.stop();
    } else {
      if (!_controller.isAnimating) _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radii = context.appRadii;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    final baseRadius = widget.borderRadius ?? radii.card;

    final baseColor = isDark ? const Color(0xFF1E1A33) : colors.softLavender;
    final highlightColor =
        isDark ? const Color(0xFF2C2648) : Colors.white.withValues(alpha: 0.8);

    if (disableAnimations) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: ShapeDecoration(
          color: baseColor,
          shape: widget.shapeBorder ??
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(baseRadius),
              ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: ShapeDecoration(
            shape: widget.shapeBorder ??
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(baseRadius),
                ),
            gradient: LinearGradient(
              begin: const Alignment(-1.0, -0.3),
              end: const Alignment(1.0, 0.3),
              stops: [
                (_controller.value - 0.3).clamp(0.0, 1.0),
                _controller.value.clamp(0.0, 1.0),
                (_controller.value + 0.3).clamp(0.0, 1.0),
              ],
              colors: [
                baseColor,
                highlightColor,
                baseColor,
              ],
            ),
          ),
        );
      },
    );
  }
}
