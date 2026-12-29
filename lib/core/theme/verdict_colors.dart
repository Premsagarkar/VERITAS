import 'package:flutter/material.dart';

@immutable
class VerdictColors extends ThemeExtension<VerdictColors> {
  final Color supported;
  final Color onSupported;
  final Color supportedContainer;
  final Color onSupportedContainer;
  final Color supportedGlow;

  final Color contradicted;
  final Color onContradicted;
  final Color contradictedContainer;
  final Color onContradictedContainer;
  final Color contradictedGlow;

  final Color unsupported;
  final Color onUnsupported;
  final Color unsupportedContainer;
  final Color onUnsupportedContainer;
  final Color unsupportedGlow;

  const VerdictColors({
    required this.supported,
    required this.onSupported,
    required this.supportedContainer,
    required this.onSupportedContainer,
    required this.supportedGlow,
    required this.contradicted,
    required this.onContradicted,
    required this.contradictedContainer,
    required this.onContradictedContainer,
    required this.contradictedGlow,
    required this.unsupported,
    required this.onUnsupported,
    required this.unsupportedContainer,
    required this.onUnsupportedContainer,
    required this.unsupportedGlow,
  });

  static const light = VerdictColors(
    supported: Color(0xFF2E9D5B),
    onSupported: Colors.white,
    supportedContainer: Color(0xFFEAF7EE),
    onSupportedContainer: Color(0xFF1E6B3E),
    supportedGlow: Color(0x332E9D5B),

    contradicted: Color(0xFFD64545),
    onContradicted: Colors.white,
    contradictedContainer: Color(0xFFFBECEC),
    onContradictedContainer: Color(0xFF9E2A2A),
    contradictedGlow: Color(0x33D64545),

    unsupported: Color(0xFFD99A2B),
    onUnsupported: Colors.white,
    unsupportedContainer: Color(0xFFFDF5E8),
    onUnsupportedContainer: Color(0xFF8F6315),
    unsupportedGlow: Color(0x33D99A2B),
  );

  static const dark = VerdictColors(
    supported: Color(0xFF2E9D5B),
    onSupported: Colors.white,
    supportedContainer: Color(0xFF133821),
    onSupportedContainer: Color(0xFFA1E7BD),
    supportedGlow: Color(0x4D2E9D5B),

    contradicted: Color(0xFFD64545),
    onContradicted: Colors.white,
    contradictedContainer: Color(0xFF421616),
    onContradictedContainer: Color(0xFFF8B8B8),
    contradictedGlow: Color(0x4DD64545),

    unsupported: Color(0xFFD99A2B),
    onUnsupported: Colors.white,
    unsupportedContainer: Color(0xFF3B2807),
    onUnsupportedContainer: Color(0xFFF5DC9E),
    unsupportedGlow: Color(0x4DD99A2B),
  );

  @override
  VerdictColors copyWith({
    Color? supported,
    Color? onSupported,
    Color? supportedContainer,
    Color? onSupportedContainer,
    Color? supportedGlow,
    Color? contradicted,
    Color? onContradicted,
    Color? contradictedContainer,
    Color? onContradictedContainer,
    Color? contradictedGlow,
    Color? unsupported,
    Color? onUnsupported,
    Color? unsupportedContainer,
    Color? onUnsupportedContainer,
    Color? unsupportedGlow,
  }) {
    return VerdictColors(
      supported: supported ?? this.supported,
      onSupported: onSupported ?? this.onSupported,
      supportedContainer: supportedContainer ?? this.supportedContainer,
      onSupportedContainer: onSupportedContainer ?? this.onSupportedContainer,
      supportedGlow: supportedGlow ?? this.supportedGlow,
      contradicted: contradicted ?? this.contradicted,
      onContradicted: onContradicted ?? this.onContradicted,
      contradictedContainer: contradictedContainer ?? this.contradictedContainer,
      onContradictedContainer: onContradictedContainer ?? this.onContradictedContainer,
      contradictedGlow: contradictedGlow ?? this.contradictedGlow,
      unsupported: unsupported ?? this.unsupported,
      onUnsupported: onUnsupported ?? this.onUnsupported,
      unsupportedContainer: unsupportedContainer ?? this.unsupportedContainer,
      onUnsupportedContainer: onUnsupportedContainer ?? this.onUnsupportedContainer,
      unsupportedGlow: unsupportedGlow ?? this.unsupportedGlow,
    );
  }

  @override
  VerdictColors lerp(ThemeExtension<VerdictColors>? other, double t) {
    if (other is! VerdictColors) {
      return this;
    }
    return VerdictColors(
      supported: Color.lerp(supported, other.supported, t)!,
      onSupported: Color.lerp(onSupported, other.onSupported, t)!,
      supportedContainer: Color.lerp(supportedContainer, other.supportedContainer, t)!,
      onSupportedContainer: Color.lerp(onSupportedContainer, other.onSupportedContainer, t)!,
      supportedGlow: Color.lerp(supportedGlow, other.supportedGlow, t)!,
      contradicted: Color.lerp(contradicted, other.contradicted, t)!,
      onContradicted: Color.lerp(onContradicted, other.onContradicted, t)!,
      contradictedContainer: Color.lerp(contradictedContainer, other.contradictedContainer, t)!,
      onContradictedContainer: Color.lerp(onContradictedContainer, other.onContradictedContainer, t)!,
      contradictedGlow: Color.lerp(contradictedGlow, other.contradictedGlow, t)!,
      unsupported: Color.lerp(unsupported, other.unsupported, t)!,
      onUnsupported: Color.lerp(onUnsupported, other.onUnsupported, t)!,
      unsupportedContainer: Color.lerp(unsupportedContainer, other.unsupportedContainer, t)!,
      onUnsupportedContainer: Color.lerp(onUnsupportedContainer, other.onUnsupportedContainer, t)!,
      unsupportedGlow: Color.lerp(unsupportedGlow, other.unsupportedGlow, t)!,
    );
  }
}

extension VerdictColorsExtension on BuildContext {
  VerdictColors get verdictColors =>
      Theme.of(this).extension<VerdictColors>() ?? VerdictColors.light;
}
