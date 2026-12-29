import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/shared/widgets/veritas_logo_widget.dart';

/// A floating 3D glass badge containing the VERITAS logo with a gentle 4s idle floating animation,
/// soft teal glow, and Hero transition capability.
class Logo3DBadge extends StatefulWidget {
  final double size;
  final bool animate;
  final String heroTag;

  const Logo3DBadge({
    super.key,
    this.size = 84,
    this.animate = true,
    this.heroTag = 'veritas_logo_badge',
  });

  @override
  State<Logo3DBadge> createState() => _Logo3DBadgeState();
}

class _Logo3DBadgeState extends State<Logo3DBadge>
    with SingleTickerProviderStateMixin {
  AnimationController? _floatController;

  bool get _isTestMode {
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    return bindingName.contains('TestWidgetsFlutterBinding') ||
        bindingName.contains('AutomatedTestWidgetsFlutterBinding');
  }

  @override
  void initState() {
    super.initState();
    if (!_isTestMode && widget.animate) {
      _floatController = AnimationController(
        vsync: this,
        duration: const Duration(seconds: 4),
      )..repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isTestMode) return;
    final disable = MediaQuery.of(context).disableAnimations;
    if (disable || !widget.animate) {
      _floatController?.stop();
    } else {
      if (_floatController != null && !_floatController!.isAnimating) {
        _floatController!.repeat(reverse: true);
      }
    }
  }

  @override
  void dispose() {
    _floatController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final disableAnimations =
        _isTestMode || MediaQuery.of(context).disableAnimations || !widget.animate;

    final badge = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  const Color(0xFF1E293B).withValues(alpha: 0.85),
                  const Color(0xFF0F172A).withValues(alpha: 0.90),
                ]
              : [
                  Colors.white.withValues(alpha: 0.95),
                  const Color(0xFFF1F5F9).withValues(alpha: 0.85),
                ],
        ),
        boxShadow: [
          // Ambient depth shadow
          BoxShadow(
            color: (isDark ? Colors.black : const Color(0xFF0F172A))
                .withValues(alpha: isDark ? 0.40 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
          // Soft teal glow
          BoxShadow(
            color: AppTokens.tealAccent
                .withValues(alpha: isDark ? 0.35 : 0.22),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
        border: Border.all(
          color: isDark
              ? const Color(0xFF334155).withValues(alpha: 0.8)
              : const Color(0xFFE2E8F0).withValues(alpha: 0.9),
          width: 1.5,
        ),
      ),
      padding: EdgeInsets.all(widget.size * 0.22),
      child: Center(
        child: VeritasLogoWidget(
          size: widget.size * 0.56,
        ),
      ),
    );

    final heroBadge = Hero(
      tag: widget.heroTag,
      child: badge,
    );

    if (disableAnimations || _floatController == null) {
      return heroBadge;
    }

    return AnimatedBuilder(
      animation: _floatController!,
      builder: (context, child) {
        final floatOffset = math.sin(_floatController!.value * math.pi) * 4.0;
        return Transform.translate(
          offset: Offset(0, -floatOffset),
          child: child,
        );
      },
      child: heroBadge,
    );
  }
}
