import 'package:flutter/material.dart';
import 'package:veritas/core/theme/theme_extensions.dart';
import 'package:veritas/core/theme/verdict_colors.dart';

/// A modern SaaS text input field featuring:
/// - Small UPPERCASE letter-spaced label (11-12sp, muted) above field
/// - 56dp height and dynamic field radius from theme
/// - 2px animated purple border + 4px soft glow ring on focus
/// - Red border + error icon and message below the field with smooth height transition
/// - 100% native FormField integration for seamless Form validation
class VeritasTextField extends FormField<String> {
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? labelText;
  final String? hintText;
  final String? helperText;
  final String? errorText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final bool showClearButton;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final bool readOnly;
  final bool autocorrect;
  final TextCapitalization textCapitalization;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final Key? fieldKey;

  VeritasTextField({
    super.key,
    this.controller,
    String? initialValue,
    this.focusNode,
    this.labelText,
    this.hintText,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.showClearButton = false,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onFieldSubmitted,
    super.validator,
    super.onSaved,
    super.autovalidateMode,
    super.enabled = true,
    this.readOnly = false,
    this.autocorrect = true,
    this.textCapitalization = TextCapitalization.none,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.fieldKey,
  }) : super(
          initialValue:
              controller != null ? controller.text : (initialValue ?? ''),
          builder: (FormFieldState<String> field) {
            final _VeritasTextFieldState state =
                field as _VeritasTextFieldState;
            return state._buildWidget();
          },
        );

  @override
  FormFieldState<String> createState() => _VeritasTextFieldState();
}

class _VeritasTextFieldState extends FormFieldState<String> {
  late FocusNode _effectiveFocusNode;
  late TextEditingController _effectiveController;
  bool _isFocused = false;
  late bool _obscureText;

  @override
  VeritasTextField get widget => super.widget as VeritasTextField;

  @override
  void initState() {
    super.initState();
    _obscureText = widget.obscureText;
    _effectiveFocusNode = widget.focusNode ?? FocusNode();
    _effectiveController = widget.controller ??
        TextEditingController(text: widget.initialValue);

    _effectiveFocusNode.addListener(_handleFocusChange);
    _effectiveController.addListener(_handleTextChange);
  }

  @override
  void didUpdateWidget(VeritasTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode != oldWidget.focusNode) {
      oldWidget.focusNode?.removeListener(_handleFocusChange);
      _effectiveFocusNode = widget.focusNode ?? FocusNode();
      _effectiveFocusNode.addListener(_handleFocusChange);
    }
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?.removeListener(_handleTextChange);
      _effectiveController = widget.controller ??
          TextEditingController(text: widget.initialValue);
      _effectiveController.addListener(_handleTextChange);
    }
    if (widget.obscureText != oldWidget.obscureText) {
      _obscureText = widget.obscureText;
    }
  }

  @override
  void dispose() {
    if (widget.focusNode == null) {
      _effectiveFocusNode.dispose();
    } else {
      _effectiveFocusNode.removeListener(_handleFocusChange);
    }

    if (widget.controller == null) {
      _effectiveController.dispose();
    } else {
      _effectiveController.removeListener(_handleTextChange);
    }

    super.dispose();
  }

  void _handleFocusChange() {
    if (_isFocused != _effectiveFocusNode.hasFocus) {
      setState(() {
        _isFocused = _effectiveFocusNode.hasFocus;
      });
    }
  }

  void _handleTextChange() {
    if (_effectiveController.text != value) {
      didChange(_effectiveController.text);
      widget.onChanged?.call(_effectiveController.text);
    }
  }

  Widget _buildWidget() {
    final colors = context.appColors;
    final radii = context.appRadii;
    final verdictColors = context.verdictColors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final currentError = widget.errorText ?? errorText;
    final hasError = currentError != null && currentError.isNotEmpty;

    final baseBorderColor = colors.border;
    final focusBorderColor = colors.primary;
    final errorBorderColor = verdictColors.contradicted;
    final fillBg = colors.surface;

    // Animated Focus / Error Shadows
    final List<BoxShadow> shadows = [];
    if (hasError) {
      shadows.add(
        BoxShadow(
          color: errorBorderColor.withValues(alpha: isDark ? 0.35 : 0.20),
          blurRadius: 8,
          spreadRadius: 1,
        ),
      );
    } else if (_isFocused) {
      shadows.add(
        BoxShadow(
          color: colors.primary.withValues(alpha: isDark ? 0.35 : 0.22),
          blurRadius: 10,
          spreadRadius: 2,
        ),
      );
    }

    Widget? suffixWidget = widget.suffixIcon;
    if (widget.obscureText) {
      suffixWidget = IconButton(
        icon: Icon(
          _obscureText
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
          size: 20,
          color: _isFocused ? colors.primary : colors.textMuted,
        ),
        onPressed: () => setState(() => _obscureText = !_obscureText),
        tooltip: _obscureText ? 'Show password' : 'Hide password',
      );
    } else if (widget.showClearButton &&
        _effectiveController.text.isNotEmpty &&
        _isFocused) {
      suffixWidget = IconButton(
        icon: Icon(Icons.cancel, size: 18, color: colors.textMuted),
        onPressed: () {
          _effectiveController.clear();
          didChange('');
          widget.onChanged?.call('');
        },
        tooltip: 'Clear text',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Static UPPERCASE letter-spaced label above Field (11-12sp, muted)
        if (widget.labelText != null) ...[
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Text(
              widget.labelText!.toUpperCase(),
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: hasError
                    ? errorBorderColor
                    : (_isFocused ? colors.primary : colors.textMuted),
              ),
            ),
          ),
        ],

        // 2. Exact 56dp Input Container with 14dp radius and focus glow ring
        AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          constraints: BoxConstraints(
            minHeight: widget.maxLines != null && widget.maxLines! > 1 ? 56 : 56,
            maxHeight: widget.maxLines != null && widget.maxLines! > 1 ? double.infinity : 56,
          ),
          decoration: BoxDecoration(
            color: fillBg,
            borderRadius: BorderRadius.circular(radii.field),
            border: Border.all(
              color: hasError
                  ? errorBorderColor
                  : (_isFocused ? focusBorderColor : baseBorderColor),
              width: _isFocused || hasError ? 2.0 : 1.0,
            ),
            boxShadow: shadows,
          ),
          child: Center(
            child: TextField(
              key: widget.fieldKey,
              controller: _effectiveController,
              focusNode: _effectiveFocusNode,
              obscureText: _obscureText,
              keyboardType: widget.keyboardType,
              textInputAction: widget.textInputAction,
              autocorrect: widget.autocorrect,
              textCapitalization: widget.textCapitalization,
              enabled: widget.enabled,
              readOnly: widget.readOnly,
              maxLines: widget.maxLines,
              minLines: widget.minLines,
              maxLength: widget.maxLength,
              onSubmitted: widget.onFieldSubmitted,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: colors.text,
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: widget.hintText,
                hintStyle: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w400,
                  color: colors.textMuted.withValues(alpha: 0.8),
                ),
                prefixIcon: widget.prefixIcon != null
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: widget.prefixIcon,
                      )
                    : null,
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
                suffixIcon: suffixWidget != null
                    ? Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: suffixWidget,
                      )
                    : null,
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: widget.prefixIcon == null ? 16 : 4,
                  vertical: 14,
                ),
                border: InputBorder.none,
                focusedBorder: InputBorder.none,
                enabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                counterText: '',
              ),
            ),
          ),
        ),

        // 3. Error / Helper Message below Field (Animated smooth transition)
        AnimatedSize(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: hasError
              ? Padding(
                  padding: const EdgeInsets.only(left: 4, top: 6),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 15,
                        color: errorBorderColor,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          currentError,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: errorBorderColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : (widget.helperText != null
                  ? Padding(
                      padding: const EdgeInsets.only(left: 4, top: 4),
                      child: Text(
                        widget.helperText!,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12,
                          color: colors.textMuted,
                        ),
                      ),
                    )
                  : const SizedBox.shrink()),
        ),
      ],
    );
  }
}
