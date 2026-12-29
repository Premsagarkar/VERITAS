import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:veritas/core/theme/app_tokens.dart';

class SettingsRowTile extends StatefulWidget {
  final IconData icon;
  final Color? iconColor;
  final Color? iconBgColor;
  final String title;
  final String summary;
  final VoidCallback onTap;
  final int index;
  final Key? tileKey;

  const SettingsRowTile({
    super.key,
    required this.icon,
    this.iconColor,
    this.iconBgColor,
    required this.title,
    required this.summary,
    required this.onTap,
    this.index = 0,
    this.tileKey,
  });

  @override
  State<SettingsRowTile> createState() => _SettingsRowTileState();
}

class _SettingsRowTileState extends State<SettingsRowTile>
    with SingleTickerProviderStateMixin {
  double _scale = 1.0;
  late AnimationController _entranceController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOut,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    ));

    // Staggered entrance delay
    final delay = Duration(milliseconds: (widget.index * 45).clamp(0, 300));
    Future.delayed(delay, () {
      if (mounted) {
        _entranceController.forward();
      }
    });
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    setState(() => _scale = 0.97);
  }

  void _onTapUp(TapUpDetails details) {
    setState(() => _scale = 1.0);
  }

  void _onTapCancel() {
    setState(() => _scale = 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    final primaryIconColor = widget.iconColor ?? colors.primary;
    final iconBackground = widget.iconBgColor ??
        (isDark
            ? primaryIconColor.withValues(alpha: 0.18)
            : primaryIconColor.withValues(alpha: 0.12));

    final childWidget = AnimatedScale(
      scale: reduceMotion ? 1.0 : _scale,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: widget.tileKey,
          borderRadius: BorderRadius.circular(AppTokens.radius16),
          onTapDown: _onTapDown,
          onTapUp: _onTapUp,
          onTapCancel: _onTapCancel,
          onTap: () {
            HapticFeedback.lightImpact();
            widget.onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Rounded icon tile
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    borderRadius: BorderRadius.circular(AppTokens.radius12),
                  ),
                  child: Center(
                    child: Icon(
                      widget.icon,
                      color: primaryIconColor,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Title + one-line current value summary
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.summary,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

                // Chevron
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: isDark ? const Color(0xFF6B6785) : const Color(0xFF9E9AB3),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (reduceMotion) {
      return childWidget;
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: childWidget,
      ),
    );
  }
}
