import 'package:flutter/material.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/shared/widgets/logo_3d_badge.dart';

/// Full brand block for auth screens:
/// - 84dp glass logo badge with soft teal glow and 4s idle float (responsive on compact screens)
/// - VERITAS wordmark in 28sp ExtraBold with letter-spacing 6
/// - Tagline "EVIDENCE YOU CAN VERIFY" in 12sp, letter-spacing 2, muted colour
/// - Keeps Hero transition from splash
class AuthBrandHeader extends StatelessWidget {
  final double badgeSize;
  final bool compact;

  const AuthBrandHeader({
    super.key,
    this.badgeSize = 84.0,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final effectiveSize = compact ? 52.0 : badgeSize;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Logo3DBadge(size: effectiveSize),
        SizedBox(height: compact ? 8.0 : 16.0),
        Text(
          'VERITAS',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: compact ? 22.0 : 28.0,
            fontWeight: FontWeight.w900,
            letterSpacing: compact ? 4.0 : 6.0,
            color: isDark ? AppTokens.textPrimaryDark : AppTokens.textPrimaryLight,
          ),
        ),
        const SizedBox(height: 2.0),
        Text(
          'EVIDENCE YOU CAN VERIFY',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: compact ? 11.0 : 12.0,
            fontWeight: FontWeight.w600,
            letterSpacing: 2.0,
            color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
          ),
        ),
      ],
    );
  }
}
