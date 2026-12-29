import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/features/settings/presentation/providers/settings_draft_provider.dart';

/// GlobalKey used to capture the root screen for the ghost cross-fade transition.
final GlobalKey ghostRepaintBoundaryKey = GlobalKey();

class GhostThemeToggle extends ConsumerStatefulWidget {
  final bool isDark;
  final ValueChanged<bool>? onToggle;
  final Key? toggleKey;

  const GhostThemeToggle({
    super.key,
    required this.isDark,
    this.onToggle,
    this.toggleKey,
  });

  @override
  ConsumerState<GhostThemeToggle> createState() => _GhostThemeToggleState();
}

class _GhostThemeToggleState extends ConsumerState<GhostThemeToggle>
    with SingleTickerProviderStateMixin {
  late AnimationController _thumbController;
  late Animation<double> _thumbPosition;
  late Animation<double> _squashAnimation;

  @override
  void initState() {
    super.initState();
    _thumbController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );

    _thumbPosition = CurvedAnimation(
      parent: _thumbController,
      curve: Curves.easeOutBack,
    );

    _squashAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.25), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 1.25, end: 1.0), weight: 60),
    ]).animate(CurvedAnimation(
      parent: _thumbController,
      curve: Curves.easeInOut,
    ));

    if (widget.isDark) {
      _thumbController.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant GhostThemeToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isDark != oldWidget.isDark) {
      if (widget.isDark) {
        _thumbController.forward();
      } else {
        _thumbController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _thumbController.dispose();
    super.dispose();
  }

  Future<void> _handleToggle() async {
    HapticFeedback.selectionClick();
    final newIsDark = !widget.isDark;

    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final overlayState = Overlay.of(context);

    if (reduceMotion || ghostRepaintBoundaryKey.currentContext == null) {
      _applyTheme(newIsDark);
      return;
    }

    try {
      final boundary = ghostRepaintBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;

      if (boundary == null) {
        _applyTheme(newIsDark);
        return;
      }

      // Capture screenshot of the current screen
      final ui.Image image = await boundary.toImage(
        pixelRatio: View.of(context).devicePixelRatio,
      );

      // Create overlay entry to display captured ghost image
      late OverlayEntry overlayEntry;
      overlayEntry = OverlayEntry(
        builder: (context) => _GhostCrossFadeOverlay(
          image: image,
          onComplete: () {
            overlayEntry.remove();
          },
        ),
      );

      overlayState.insert(overlayEntry);

      // Apply theme switch underneath immediately
      _applyTheme(newIsDark);
    } catch (e) {
      // Graceful fallback
      _applyTheme(newIsDark);
    }
  }

  void _applyTheme(bool newIsDark) {
    if (widget.onToggle != null) {
      widget.onToggle!(newIsDark);
    } else {
      final mode = newIsDark ? ThemeMode.dark : ThemeMode.light;
      ref.read(settingsDraftProvider.notifier).applyImmediateThemeMode(mode);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = widget.isDark;

    return Semantics(
      button: true,
      label: isDark ? 'Switch to light mode' : 'Switch to dark mode',
      child: GestureDetector(
        key: widget.toggleKey ?? const Key('theme_dark_radio'),
        onTap: _handleToggle,
        behavior: HitTestBehavior.opaque,
        child: AnimatedBuilder(
          animation: _thumbController,
          builder: (context, child) {
            final t = _thumbPosition.value;
            final squash = _squashAnimation.value;

            return Container(
              width: 58,
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                color: Color.lerp(
                  const Color(0xFFE2E8F0),
                  const Color(0xFF1E1B4B),
                  t,
                ),
                border: Border.all(
                  color: Color.lerp(
                    const Color(0xFFCBD5E1),
                    colors.primary.withValues(alpha: 0.5),
                    t,
                  )!,
                  width: 1.5,
                ),
              ),
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  // Sun/Moon background hint icons
                  Positioned(
                    left: 4,
                    child: Opacity(
                      opacity: (1 - t).clamp(0.0, 1.0),
                      child: const Icon(
                        Icons.wb_sunny_rounded,
                        size: 14,
                        color: Color(0xFFF59E0B),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 4,
                    child: Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: const Icon(
                        Icons.nightlight_round,
                        size: 14,
                        color: Color(0xFF93C5FD),
                      ),
                    ),
                  ),
                  // Sliding, squashing thumb
                  Align(
                    alignment: Alignment(
                      lerpDouble(-1.0, 1.0, t)!,
                      0.0,
                    ),
                    child: Transform.scale(
                      scaleX: squash,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color.lerp(
                            Colors.white,
                            colors.primary,
                            t,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33000000),
                              blurRadius: 4,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Icon(
                            isDark ? Icons.nightlight_round : Icons.wb_sunny_rounded,
                            size: 14,
                            color: isDark ? Colors.white : const Color(0xFFF59E0B),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  double? lerpDouble(num a, num b, double t) => a + (b - a) * t;
}

class _GhostCrossFadeOverlay extends StatefulWidget {
  final ui.Image image;
  final VoidCallback onComplete;

  const _GhostCrossFadeOverlay({
    required this.image,
    required this.onComplete,
  });

  @override
  State<_GhostCrossFadeOverlay> createState() => _GhostCrossFadeOverlayState();
}

class _GhostCrossFadeOverlayState extends State<_GhostCrossFadeOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    // 350ms duration ghost cross-fade with blur as required
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );

    _fadeController.forward().whenComplete(() {
      widget.onComplete();
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _fadeController,
      builder: (context, child) {
        final progress = _fadeController.value;
        final opacity = (1.0 - progress).clamp(0.0, 1.0);
        final blurSigma = progress * 3.5;

        return IgnorePointer(
          child: Opacity(
            opacity: opacity,
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: blurSigma,
                sigmaY: blurSigma,
              ),
              child: RawImage(
                image: widget.image,
                fit: BoxFit.fill,
                width: MediaQuery.of(context).size.width,
                height: MediaQuery.of(context).size.height,
              ),
            ),
          ),
        );
      },
    );
  }
}
