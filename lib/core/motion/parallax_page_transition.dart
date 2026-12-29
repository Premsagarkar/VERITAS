import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Parallax page transition:
/// Incoming page slides in from the right while outgoing page shifts left ~30% and dims slightly,
/// 320ms, via go_router CustomTransitionPage.
CustomTransitionPage<T> buildParallaxTransitionPage<T>({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 320),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
        return child;
      }

      // Incoming page slides in from right
      final primarySlide = Tween<Offset>(
        begin: const Offset(1.0, 0.0),
        end: Offset.zero,
      ).animate(
        CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        ),
      );

      // Outgoing page shifts left by ~30%
      final secondarySlide = Tween<Offset>(
        begin: Offset.zero,
        end: const Offset(-0.3, 0.0),
      ).animate(
        CurvedAnimation(
          parent: secondaryAnimation,
          curve: Curves.easeOutCubic,
        ),
      );

      // Outgoing page dims slightly
      final secondaryDim = Tween<double>(
        begin: 1.0,
        end: 0.75,
      ).animate(
        CurvedAnimation(
          parent: secondaryAnimation,
          curve: Curves.easeOutCubic,
        ),
      );

      return SlideTransition(
        position: secondarySlide,
        child: FadeTransition(
          opacity: secondaryDim,
          child: SlideTransition(
            position: primarySlide,
            child: child,
          ),
        ),
      );
    },
  );
}
