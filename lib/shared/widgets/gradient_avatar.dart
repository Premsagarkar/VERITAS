import 'package:flutter/material.dart';
import 'package:veritas/core/theme/theme_extensions.dart';

/// A circular user avatar showing initials over a rich purple gradient.
class GradientAvatar extends StatelessWidget {
  final String? name;
  final String? initials;
  final double size;
  final String? imageUrl;
  final LinearGradient? gradient;
  final VoidCallback? onTap;

  const GradientAvatar({
    super.key,
    this.name,
    this.initials,
    this.size = 44.0,
    this.imageUrl,
    this.gradient,
    this.onTap,
  });

  String _deriveInitials() {
    if (initials != null && initials!.isNotEmpty) {
      return initials!.toUpperCase();
    }
    if (name == null || name!.trim().isEmpty) {
      return 'V';
    }
    final parts = name!.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final effectiveGradient = gradient ?? colors.primaryGradient;
    final text = _deriveInitials();

    Widget avatarWidget = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: effectiveGradient,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.primary.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Text(
          text,
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: size * 0.4,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );

    if (imageUrl != null && imageUrl!.isNotEmpty) {
      avatarWidget = ClipOval(
        child: Image.network(
          imageUrl!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => avatarWidget,
        ),
      );
    }

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        child: avatarWidget,
      );
    }

    return avatarWidget;
  }
}
