import 'package:flutter/material.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/core/theme/verdict_colors.dart';

/// A verdict badge chip with glowing indicator, soft tinted container, and icon.
class VerdictChip extends StatelessWidget {
  final String verdict;
  final bool compact;
  final bool showIcon;

  const VerdictChip({
    super.key,
    required this.verdict,
    this.compact = false,
    this.showIcon = true,
  });

  @override
  Widget build(BuildContext context) {
    final verdictColors = context.verdictColors;
    final normalized = verdict.toUpperCase().trim();

    Color fg;
    Color bg;
    Color glow;
    IconData icon;
    String label;

    if (normalized == 'SUPPORTED') {
      fg = verdictColors.supported;
      bg = verdictColors.supportedContainer;
      glow = verdictColors.supportedGlow;
      icon = Icons.check_circle_rounded;
      label = 'SUPPORTED';
    } else if (normalized == 'CONTRADICTED') {
      fg = verdictColors.contradicted;
      bg = verdictColors.contradictedContainer;
      glow = verdictColors.contradictedGlow;
      icon = Icons.cancel_rounded;
      label = 'CONTRADICTED';
    } else if (normalized == 'RATE_LIMITED') {
      fg = verdictColors.unsupported;
      bg = verdictColors.unsupportedContainer;
      glow = verdictColors.unsupportedGlow;
      icon = Icons.hourglass_disabled_rounded;
      label = 'Could not verify (rate limit)';
    } else {
      fg = verdictColors.unsupported;
      bg = verdictColors.unsupportedContainer;
      glow = verdictColors.unsupportedGlow;
      icon = Icons.help_rounded;
      label = 'UNSUPPORTED';
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 3 : 6,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTokens.radiusPill),
        border: Border.all(color: fg.withValues(alpha: 0.35), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: glow.withValues(alpha: 0.3),
            blurRadius: 6,
            spreadRadius: 0,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showIcon) ...[
            Icon(icon, size: compact ? 12 : 15, color: fg),
            SizedBox(width: compact ? 4 : 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: compact ? 10 : 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}
