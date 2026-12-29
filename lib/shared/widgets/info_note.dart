import 'package:flutter/material.dart';
import 'package:veritas/core/theme/theme_extensions.dart';

/// A soft lavender info note box with an icon and helpful text.
class InfoNote extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color? iconColor;
  final Widget? trailing;

  const InfoNote({
    super.key,
    required this.text,
    this.icon = Icons.info_outline_rounded,
    this.iconColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radii = context.appRadii;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final effectiveIconColor = iconColor ?? colors.primary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: colors.softLavender,
        borderRadius: BorderRadius.circular(radii.card < 16 ? radii.card : 16),
        border: Border.all(
          color: isDark ? colors.border : const Color(0xFFDDD7F0),
          width: 1.0,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 20,
            color: effectiveIconColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: colors.text,
                height: 1.35,
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}
