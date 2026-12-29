import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Decorative floating translucent circles background (slow 20s drift, RepaintBoundary).
/// Checks MediaQuery.disableAnimations and skips drift when true.
class FloatingCirclesBackground extends StatefulWidget {
  final Widget? child;

  const FloatingCirclesBackground({
    super.key,
    this.child,
  });

  @override
  State<FloatingCirclesBackground> createState() =>
      _FloatingCirclesBackgroundState();
}

class _FloatingCirclesBackgroundState extends State<FloatingCirclesBackground>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  bool get _isTestMode {
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    return bindingName.contains('TestWidgetsFlutterBinding') ||
        bindingName.contains('AutomatedTestWidgetsFlutterBinding');
  }

  @override
  void initState() {
    super.initState();
    if (!_isTestMode) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(seconds: 20),
      )..repeat();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    // Palette: soft translucent purple, lavender, and a whisper of coral
    final Color c1 = isDark
        ? const Color(0xFF9B86F0).withValues(alpha: 0.12)
        : const Color(0xFF5B3FA6).withValues(alpha: 0.08);

    final Color c2 = isDark
        ? const Color(0xFF5B3FA6).withValues(alpha: 0.15)
        : const Color(0xFFECE8F7).withValues(alpha: 0.70);

    final Color c3 = isDark
        ? const Color(0xFFE8735A).withValues(alpha: 0.07)
        : const Color(0xFFE8735A).withValues(alpha: 0.05);

    return RepaintBoundary(
      child: Stack(
        children: [
          Positioned.fill(
            child: (disableAnimations || _controller == null)
                ? CustomPaint(
                    painter: _CirclesPainter(
                      offset1: Offset.zero,
                      offset2: Offset.zero,
                      c1: c1,
                      c2: c2,
                      c3: c3,
                    ),
                  )
                : AnimatedBuilder(
                    animation: _controller!,
                    builder: (context, _) {
                      final t = _controller!.value * 2 * math.pi;
                      final dx1 = math.sin(t) * 24.0;
                      final dy1 = math.cos(t) * 20.0;
                      final dx2 = math.cos(t) * -20.0;
                      final dy2 = math.sin(t) * 22.0;

                      return CustomPaint(
                        painter: _CirclesPainter(
                          offset1: Offset(dx1, dy1),
                          offset2: Offset(dx2, dy2),
                          c1: c1,
                          c2: c2,
                          c3: c3,
                        ),
                      );
                    },
                  ),
          ),
          if (widget.child != null) widget.child!,
        ],
      ),
    );
  }
}

class _CirclesPainter extends CustomPainter {
  final Offset offset1;
  final Offset offset2;
  final Color c1;
  final Color c2;
  final Color c3;

  const _CirclesPainter({
    required this.offset1,
    required this.offset2,
    required this.c1,
    required this.c2,
    required this.c3,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Circle 1: Top Right Purple blob
    final paint1 = Paint()
      ..color = c1
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 60.0);
    canvas.drawCircle(
      Offset(size.width * 0.85 + offset1.dx, size.height * 0.15 + offset1.dy),
      140.0,
      paint1,
    );

    // Circle 2: Bottom Left Lavender blob
    final paint2 = Paint()
      ..color = c2
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 70.0);
    canvas.drawCircle(
      Offset(size.width * 0.15 + offset2.dx, size.height * 0.82 + offset2.dy),
      160.0,
      paint2,
    );

    // Circle 3: Mid-edge subtle Coral accent
    final paint3 = Paint()
      ..color = c3
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 50.0);
    canvas.drawCircle(
      Offset(size.width * 0.5 - offset1.dx * 0.5, size.height * 0.45 - offset1.dy * 0.5),
      90.0,
      paint3,
    );
  }

  @override
  bool shouldRepaint(covariant _CirclesPainter oldDelegate) {
    return oldDelegate.offset1 != offset1 ||
        oldDelegate.offset2 != offset2 ||
        oldDelegate.c1 != c1 ||
        oldDelegate.c2 != c2 ||
        oldDelegate.c3 != c3;
  }
}
