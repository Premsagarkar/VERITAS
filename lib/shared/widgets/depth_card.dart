import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:veritas/core/theme/app_tokens.dart';

/// A premium SaaS card with layered ambient and key-light shadows, a 1px
/// gradient highlight border, and an interactive 3D perspective tilt
/// responding to mouse hover and touch drag gestures with spring-back.
class DepthCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? backgroundColor;
  final Border? border;
  final bool enableTilt;
  final double maxTiltAngleDegrees;
  final double elevation;
  final bool clipContent;
  final Color? glowColor;
  final double? glowAlpha;

  const DepthCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.margin,
    this.borderRadius = 24.0,
    this.backgroundColor,
    this.border,
    this.enableTilt = true,
    this.maxTiltAngleDegrees = 4.0,
    this.elevation = 1.0,
    this.clipContent = true,
    this.glowColor,
    this.glowAlpha,
  });

  @override
  State<DepthCard> createState() => _DepthCardState();
}

class _DepthCardState extends State<DepthCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _tiltController;
  late Animation<double> _tiltXAnim;
  late Animation<double> _tiltYAnim;

  double _currentTiltX = 0.0;
  double _currentTiltY = 0.0;
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _tiltController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    )..addListener(() {
        setState(() {
          _currentTiltX = _tiltXAnim.value;
          _currentTiltY = _tiltYAnim.value;
        });
      });
    _tiltXAnim = const AlwaysStoppedAnimation(0.0);
    _tiltYAnim = const AlwaysStoppedAnimation(0.0);
  }

  @override
  void dispose() {
    _tiltController.dispose();
    super.dispose();
  }

  void _resetTilt() {
    _tiltXAnim = Tween<double>(begin: _currentTiltX, end: 0.0).animate(
      CurvedAnimation(parent: _tiltController, curve: Curves.easeOutBack),
    );
    _tiltYAnim = Tween<double>(begin: _currentTiltY, end: 0.0).animate(
      CurvedAnimation(parent: _tiltController, curve: Curves.easeOutBack),
    );
    _tiltController.forward(from: 0.0);
  }

  void _updateTilt(Offset localPosition, Size size) {
    if (!widget.enableTilt || size.width == 0 || size.height == 0) return;

    final maxRad = widget.maxTiltAngleDegrees * (math.pi / 180.0);
    final dx = ((localPosition.dx / size.width) - 0.5) * 2.0;
    final dy = ((localPosition.dy / size.height) - 0.5) * 2.0;

    final clampedDx = dx.clamp(-1.0, 1.0);
    final clampedDy = dy.clamp(-1.0, 1.0);

    setState(() {
      _currentTiltX = -clampedDy * maxRad;
      _currentTiltY = clampedDx * maxRad;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    final bgColor = widget.backgroundColor ??
        (isDark ? AppTokens.surfaceDark : AppTokens.surfaceLight);

    // 1px gradient border: (white 90% -> border grey 40% to fake a light edge)
    final highlightGradient = isDark
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF60A5FA).withValues(alpha: 0.28),
              const Color(0xFF1E293B).withValues(alpha: 0.60),
            ],
          )
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.90),
              const Color(0xFFE2E8F0).withValues(alpha: 0.40),
            ],
          );

    // Two layered shadows:
    // (0 24 48 -12 rgba(55,48,163,0.18) and 0 4 12 rgba(11,18,32,0.06))
    final shadows = isDark
        ? [
            BoxShadow(
              color: (widget.glowColor ?? const Color(0xFF4F46E5))
                  .withValues(alpha: widget.glowAlpha ?? 0.20),
              blurRadius: 40,
              spreadRadius: -8,
              offset: const Offset(0, 20),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.50),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ]
        : [
            BoxShadow(
              color: const Color(0xFF3730A3).withValues(alpha: 0.18),
              blurRadius: 48,
              spreadRadius: -12,
              offset: const Offset(0, 24),
            ),
            BoxShadow(
              color: const Color(0xFF0B1220).withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ];

    final transform = Matrix4.identity();
    if (!disableAnimations && widget.enableTilt) {
      transform.setEntry(3, 2, 0.001); // Perspective
      transform.rotateX(_currentTiltX);
      transform.rotateY(_currentTiltY);
      if (_isHovered && !_isPressed) {
        transform.setTranslationRaw(0.0, -2.0, 0.0);
      }
    }

    Widget cardBody = Container(
      padding: widget.padding ?? const EdgeInsets.all(24.0),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        boxShadow: shadows,
      ),
      child: Material(
        color: Colors.transparent,
        child: widget.clipContent
            ? ClipRRect(
                borderRadius: BorderRadius.circular(math.max(0.0, widget.borderRadius - 1)),
                child: widget.child,
              )
            : widget.child,
      ),
    );

    // Inner highlight border wrapper
    Widget styledCard = Container(
      margin: widget.margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        gradient: highlightGradient,
      ),
      padding: const EdgeInsets.all(1.0), // 1px highlight border
      child: cardBody,
    );

    if (widget.onTap != null || widget.enableTilt) {
      styledCard = MouseRegion(
        onEnter: (_) {
          if (!mounted) return;
          setState(() => _isHovered = true);
        },
        onExit: (_) {
          if (!mounted) return;
          setState(() => _isHovered = false);
          _resetTilt();
        },
        onHover: (event) {
          final box = context.findRenderObject() as RenderBox?;
          if (box != null && box.hasSize) {
            _updateTilt(event.localPosition, box.size);
          }
        },
        child: GestureDetector(
          onTapDown: (details) {
            final box = context.findRenderObject() as RenderBox?;
            if (box != null && box.hasSize) {
              _updateTilt(details.localPosition, box.size);
            }
            if (widget.onTap != null) {
              HapticFeedback.selectionClick();
              setState(() => _isPressed = true);
            }
          },
          onTapUp: (_) {
            setState(() => _isPressed = false);
            _resetTilt();
          },
          onTapCancel: () {
            setState(() => _isPressed = false);
            _resetTilt();
          },
          onPanUpdate: (details) {
            final box = context.findRenderObject() as RenderBox?;
            if (box != null && box.hasSize) {
              _updateTilt(details.localPosition, box.size);
            }
          },
          onPanEnd: (_) => _resetTilt(),
          onPanCancel: () => _resetTilt(),
          onTap: widget.onTap,
          child: styledCard,
        ),
      );
    }

    return RepaintBoundary(
      child: AnimatedContainer(
        duration: disableAnimations ? Duration.zero : AppTokens.durationFast,
        curve: AppTokens.curveEaseOut,
        transform: transform,
        transformAlignment: Alignment.center,
        child: styledCard,
      ),
    );
  }
}
