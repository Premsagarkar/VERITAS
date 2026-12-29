import 'package:flutter/material.dart';
import 'package:veritas/core/theme/theme_extensions.dart';

/// A rounded-square icon tile with soft tinted lavender/purple background.
class IconTile extends StatelessWidget {
  final IconData icon;
  final double size;
  final double iconSize;
  final Color? backgroundColor;
  final Color? iconColor;
  final double? borderRadius;
  final VoidCallback? onTap;

  const IconTile({
    super.key,
    required this.icon,
    this.size = 56.0,
    this.iconSize = 26.0,
    this.backgroundColor,
    this.iconColor,
    this.borderRadius,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radii = context.appRadii;

    final bg = backgroundColor ?? colors.softLavender;
    final fg = iconColor ?? colors.primary;
    final radius = borderRadius ?? (radii.card < 18 ? radii.card : 18);

    Widget content = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.6),
          width: 1.0,
        ),
      ),
      child: Center(
        child: Icon(
          icon,
          size: iconSize,
          color: fg,
        ),
      ),
    );

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        child: content,
      );
    }

    return content;
  }
}
