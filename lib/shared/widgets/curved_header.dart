import 'package:flutter/material.dart';
import 'package:veritas/core/theme/theme_extensions.dart';

/// A curved top header with rich purple gradient and 32dp bottom corner radius.
class CurvedHeader extends StatelessWidget {
  final String? wordmark;
  final String? title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final Widget? child;
  final double? height;

  const CurvedHeader({
    super.key,
    this.wordmark = 'VERITAS',
    this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.child,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radii = context.appRadii;
    final topPadding = MediaQuery.of(context).padding.top;

    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        gradient: colors.primaryGradient,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(radii.header),
          bottomRight: Radius.circular(radii.header),
        ),
        boxShadow: [
          BoxShadow(
            color: colors.primaryDark.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, topPadding > 0 ? 8 : 20, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (leading != null || trailing != null)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    leading ?? const SizedBox(width: 40),
                    if (wordmark != null && wordmark!.isNotEmpty)
                      _buildWordmark(),
                    trailing ?? const SizedBox(width: 40),
                  ],
                )
              else if (wordmark != null && wordmark!.isNotEmpty) ...[
                _buildWordmark(),
                const SizedBox(height: 12),
              ],
              if (title != null) ...[
                Text(
                  title!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              if (subtitle != null) ...[
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
              if (child != null) child!,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWordmark() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 1,
        ),
      ),
      child: Text(
        wordmark!,
        style: const TextStyle(
          fontFamily: 'Nunito',
          fontSize: 12,
          fontWeight: FontWeight.w900,
          letterSpacing: 2.2,
          color: Colors.white,
        ),
      ),
    );
  }
}
