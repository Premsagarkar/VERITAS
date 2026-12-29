import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:veritas/core/theme/app_tokens.dart';

class FloatingNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final Key? key;

  const FloatingNavItem({
    required this.icon,
    required this.activeIcon,
    this.label = '',
    this.key,
  });
}

/// A floating pill-shaped bottom navigation bar with frosted glass backdrop,
/// icon-only display, active icon scale animation, and a small dot indicator below the active icon.
class FloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<FloatingNavItem> items;

  const FloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bgColor = isDark
        ? AppTokens.surfaceDark.withValues(alpha: 0.90)
        : Colors.white.withValues(alpha: 0.92);

    final borderColor = isDark
        ? AppTokens.borderDark
        : AppTokens.borderLight;

    final activeColor = isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo;
    final inactiveColor = isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 12),
        child: Container(
          height: 60,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusPill),
            boxShadow: isDark ? AppTokens.elevationL3Dark : AppTokens.elevationL3Light,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTokens.radiusPill),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                  border: Border.all(color: borderColor, width: 1.0),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(items.length, (index) {
                    final item = items[index];
                    final isSelected = index == currentIndex;

                    return Expanded(
                      child: GestureDetector(
                        key: item.key,
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (currentIndex != index) {
                            HapticFeedback.lightImpact();
                            onTap(index);
                          }
                        },
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                scale: isSelected ? 1.18 : 1.0,
                                duration: AppTokens.durationNormal,
                                curve: AppTokens.curveSpringy,
                                child: Icon(
                                  isSelected ? item.activeIcon : item.icon,
                                  size: 24,
                                  color: isSelected ? activeColor : inactiveColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              AnimatedContainer(
                                duration: AppTokens.durationNormal,
                                curve: AppTokens.curveEaseOut,
                                width: isSelected ? 5.0 : 0.0,
                                height: isSelected ? 5.0 : 0.0,
                                decoration: BoxDecoration(
                                  color: isSelected ? activeColor : Colors.transparent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
