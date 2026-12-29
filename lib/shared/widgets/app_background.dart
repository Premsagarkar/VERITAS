import 'package:flutter/material.dart';
import 'package:veritas/core/motion/floating_circles_background.dart';

/// AppBackground uses FloatingCirclesBackground to provide the decorative
/// floating translucent circles background (slow 20s drift, wrapped in RepaintBoundary,
/// respects MediaQuery.disableAnimations).
class AppBackground extends StatelessWidget {
  final Widget? child;
  final bool animate;

  const AppBackground({
    super.key,
    this.child,
    this.animate = true,
  });

  @override
  Widget build(BuildContext context) {
    return FloatingCirclesBackground(
      child: child ?? const SizedBox.shrink(),
    );
  }
}
