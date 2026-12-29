import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:veritas/core/constants/app_constants.dart';

class VeritasLogoWidget extends StatelessWidget {
  final double size;
  final bool showWordmark;
  final bool showTagline;

  const VeritasLogoWidget({
    super.key,
    this.size = 120,
    this.showWordmark = false,
    this.showTagline = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget iconWidget = SvgPicture.asset(
      'assets/branding/veritas_logo.svg',
      width: size,
      height: size,
    );

    if (!showWordmark) {
      return iconWidget;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        iconWidget,
        const SizedBox(height: 16),
        Text(
          AppConstants.appName,
          style: TextStyle(
            fontSize: size * 0.28,
            fontWeight: FontWeight.w900,
            letterSpacing: 6,
            color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
          ),
        ),
        if (showTagline) ...[
          const SizedBox(height: 6),
          Text(
            AppConstants.appTagline.toUpperCase(),
            style: TextStyle(
              fontSize: size * 0.11,
              fontWeight: FontWeight.w600,
              letterSpacing: 2.5,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            ),
          ),
        ],
      ],
    );
  }
}
