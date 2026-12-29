import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/core/theme/theme_extensions.dart';

enum VeritasButtonVariant {
  primary,
  secondary,
  soft,
  ghost,
  danger,
}

class VeritasButton extends StatefulWidget {
  final String text;
  final VoidCallback? onPressed;
  final VeritasButtonVariant variant;
  final bool isLoading;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final double height;
  final double? width;
  final Key? buttonKey;

  const VeritasButton({
    super.key,
    required this.text,
    this.onPressed,
    this.variant = VeritasButtonVariant.primary,
    this.isLoading = false,
    this.leadingIcon,
    this.trailingIcon,
    this.height = 56.0,
    this.width,
    this.buttonKey,
  });

  const VeritasButton.soft({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.leadingIcon,
    this.trailingIcon,
    this.height = 56.0,
    this.width,
    this.buttonKey,
  }) : variant = VeritasButtonVariant.soft;

  const VeritasButton.ghost({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.leadingIcon,
    this.trailingIcon,
    this.height = 56.0,
    this.width,
    this.buttonKey,
  }) : variant = VeritasButtonVariant.ghost;

  @override
  State<VeritasButton> createState() => _VeritasButtonState();
}

class _VeritasButtonState extends State<VeritasButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scaleController;
  late final Animation<double> _scaleAnimation;
  bool _isHovered = false;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  bool get _isEnabled => widget.onPressed != null && !widget.isLoading;

  void _onTapDown(TapDownDetails details) {
    if (_isEnabled) {
      HapticFeedback.lightImpact();
      _scaleController.forward();
    }
  }

  void _onTapUp(TapUpDetails details) {
    if (_isEnabled) {
      _scaleController.reverse();
    }
  }

  void _onTapCancel() {
    if (_isEnabled) {
      _scaleController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radii = context.appRadii;
    final shadows = context.appShadows;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    final borderRadius = BorderRadius.circular(radii.button);

    BoxDecoration decoration;
    Color textColor;

    final isSecondaryOrSoft = widget.variant == VeritasButtonVariant.secondary ||
        widget.variant == VeritasButtonVariant.soft;

    if (widget.variant == VeritasButtonVariant.primary) {
      textColor = Colors.white;
      decoration = BoxDecoration(
        borderRadius: borderRadius,
        gradient: _isEnabled
            ? (_isHovered
                ? LinearGradient(
                    colors: [
                      colors.primaryDark,
                      colors.primary,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : colors.primaryGradient)
            : LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E1A33), const Color(0xFF2B2544)]
                    : [const Color(0xFFE2DDF0), const Color(0xFFD3CCE5)],
              ),
        boxShadow: _isEnabled
            ? [
                BoxShadow(
                  color: colors.primary.withValues(alpha: _isHovered ? 0.40 : 0.28),
                  blurRadius: _isHovered ? 20 : 14,
                  spreadRadius: _isHovered ? 1 : 0,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
        border: _isFocused
            ? Border.all(color: colors.primaryLight, width: 2)
            : null,
      );
    } else if (isSecondaryOrSoft) {
      textColor = colors.primary;
      decoration = BoxDecoration(
        borderRadius: borderRadius,
        color: _isEnabled
            ? (_isHovered
                ? (isDark ? const Color(0xFF2B2446) : const Color(0xFFDFD9F2))
                : colors.softLavender)
            : (isDark ? const Color(0xFF181528) : const Color(0xFFF2F0F7)),
        border: Border.all(
          color: _isFocused
              ? colors.primary
              : (isDark ? colors.border : colors.border),
          width: _isFocused ? 2 : 1.0,
        ),
        boxShadow: _isHovered && _isEnabled ? shadows.softShadow : null,
      );
    } else if (widget.variant == VeritasButtonVariant.ghost) {
      textColor = colors.primary;
      decoration = BoxDecoration(
        borderRadius: borderRadius,
        color: _isHovered && _isEnabled
            ? colors.softLavender.withValues(alpha: 0.6)
            : Colors.transparent,
        border: _isFocused
            ? Border.all(color: colors.primary, width: 1.5)
            : null,
      );
    } else {
      // Danger variant
      textColor = Colors.white;
      decoration = BoxDecoration(
        borderRadius: borderRadius,
        gradient: _isEnabled
            ? const LinearGradient(
                colors: [Color(0xFFDC2626), Color(0xFFEF4444)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: !_isEnabled ? const Color(0xFF94A3B8) : null,
        boxShadow: _isEnabled
            ? [
                BoxShadow(
                  color: const Color(0xFFDC2626).withValues(alpha: 0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      );
    }

    final content = widget.isLoading
        ? SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(
                isSecondaryOrSoft || widget.variant == VeritasButtonVariant.ghost
                    ? colors.primary
                    : Colors.white,
              ),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.leadingIcon != null) ...[
                Icon(widget.leadingIcon, size: 20, color: textColor),
                const SizedBox(width: AppTokens.space8),
              ],
              Flexible(
                child: Text(
                  widget.text,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    color: _isEnabled
                        ? textColor
                        : (isDark ? const Color(0xFF716B88) : const Color(0xFFA19CAF)),
                  ),
                ),
              ),
              if (widget.trailingIcon != null) ...[
                const SizedBox(width: AppTokens.space8),
                Icon(widget.trailingIcon, size: 20, color: textColor),
              ],
            ],
          );

    return FocusableActionDetector(
      onShowFocusHighlight: (v) => setState(() => _isFocused = v),
      child: MouseRegion(
        cursor: _isEnabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          key: widget.buttonKey,
          behavior: HitTestBehavior.opaque,
          onTap: _isEnabled ? widget.onPressed : null,
          onTapDown: _onTapDown,
          onTapUp: _onTapUp,
          onTapCancel: _onTapCancel,
          child: AnimatedBuilder(
            animation: _scaleAnimation,
            builder: (context, child) {
              final scale = disableAnimations ? 1.0 : _scaleAnimation.value;
              final translateY = (!disableAnimations && _isHovered && _isEnabled)
                  ? -1.5
                  : 0.0;

              return Transform.translate(
                offset: Offset(0.0, translateY),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.center,
                  child: child,
                ),
              );
            },
            child: AnimatedContainer(
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 120),
              curve: Curves.easeOutCubic,
              height: widget.height,
              width: widget.width ?? double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space20,
              ),
              decoration: decoration,
              alignment: Alignment.center,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
