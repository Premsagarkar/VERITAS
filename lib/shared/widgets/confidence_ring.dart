import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:veritas/core/theme/app_tokens.dart';

/// An animated circular confidence ring gauge with a smooth sweep gradient arc.
class ConfidenceRing extends StatefulWidget {
  final double score; // 0.0 to 1.0
  final double size;
  final double strokeWidth;
  final TextStyle? textStyle;
  final Color? color;
  final bool showLabel;

  const ConfidenceRing({
    super.key,
    required this.score,
    this.size = 72,
    this.strokeWidth = 6,
    this.textStyle,
    this.color,
    this.showLabel = true,
  });

  @override
  State<ConfidenceRing> createState() => _ConfidenceRingState();
}

class _ConfidenceRingState extends State<ConfidenceRing> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _animation = Tween<double>(begin: 0.0, end: widget.score.clamp(0.0, 1.0)).animate(
      CurvedAnimation(parent: _controller, curve: AppTokens.curveEaseOut),
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(ConfidenceRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.score != widget.score) {
      _animation = Tween<double>(
        begin: _animation.value,
        end: widget.score.clamp(0.0, 1.0),
      ).animate(
        CurvedAnimation(parent: _controller, curve: AppTokens.curveEaseOut),
      );
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    final ringColor = widget.color ??
        (widget.score >= 0.75
            ? AppTokens.verdictGreen
            : (widget.score >= 0.45 ? AppTokens.verdictAmber : AppTokens.verdictRed));

    final trackColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          RepaintBoundary(
            child: disableAnimations
                ? CustomPaint(
                    size: Size(widget.size, widget.size),
                    painter: _RingPainter(
                      progress: widget.score.clamp(0.0, 1.0),
                      strokeWidth: widget.strokeWidth,
                      ringColor: ringColor,
                      trackColor: trackColor,
                    ),
                  )
                : AnimatedBuilder(
                    animation: _animation,
                    builder: (context, _) {
                      return CustomPaint(
                        size: Size(widget.size, widget.size),
                        painter: _RingPainter(
                          progress: _animation.value,
                          strokeWidth: widget.strokeWidth,
                          ringColor: ringColor,
                          trackColor: trackColor,
                        ),
                      );
                    },
                  ),
          ),
          if (widget.showLabel)
            AnimatedBuilder(
              animation: disableAnimations ? const AlwaysStoppedAnimation(1.0) : _animation,
              builder: (context, _) {
                final displayScore = disableAnimations
                    ? (widget.score * 100).toInt()
                    : (_animation.value * 100).toInt();
                return Text(
                  '$displayScore%',
                  style: widget.textStyle ??
                      TextStyle(
                        fontSize: widget.size * 0.24,
                        fontWeight: FontWeight.w800,
                        color: isDark ? AppTokens.textPrimaryDark : AppTokens.textPrimaryLight,
                      ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color ringColor;
  final Color trackColor;

  _RingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.ringColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // Background track
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    // Progress arc
    final sweepAngle = 2 * math.pi * progress;
    final arcPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2, // Start at top
      sweepAngle,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.trackColor != trackColor;
  }
}
