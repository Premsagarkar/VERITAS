import 'package:flutter/material.dart';
import 'package:veritas/core/theme/app_tokens.dart';

/// An animated number counter that smoothly counts up to its target value.
class AnimatedCounter extends StatelessWidget {
  final num value;
  final Duration duration;
  final TextStyle? style;
  final String prefix;
  final String suffix;
  final int fractionDigits;

  const AnimatedCounter({
    super.key,
    required this.value,
    this.duration = AppTokens.durationSlow,
    this.style,
    this.prefix = '',
    this.suffix = '',
    this.fractionDigits = 0,
  });

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    if (disableAnimations) {
      final formatted = fractionDigits == 0
          ? value.toInt().toString()
          : value.toStringAsFixed(fractionDigits);
      return Text('$prefix$formatted$suffix', style: style);
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: value.toDouble()),
      duration: duration,
      curve: AppTokens.curveEaseOut,
      builder: (context, val, child) {
        final formatted = fractionDigits == 0
            ? val.toInt().toString()
            : val.toStringAsFixed(fractionDigits);
        return Text('$prefix$formatted$suffix', style: style);
      },
    );
  }
}
