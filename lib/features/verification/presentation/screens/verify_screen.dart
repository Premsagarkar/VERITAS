import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:veritas/core/network/connectivity_service.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/core/theme/app_tokens.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/shared/widgets/app_background.dart';
import 'package:veritas/shared/widgets/offline_banner.dart';

class VerifyScreen extends ConsumerStatefulWidget {
  const VerifyScreen({super.key});

  @override
  ConsumerState<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends ConsumerState<VerifyScreen> {
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contextController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;
  bool _showAdvanced = false;

  static const int minCharLimit = 10;
  static const int maxCharLimit = 25000;

  @override
  void dispose() {
    _textController.dispose();
    _titleController.dispose();
    _contextController.dispose();
    super.dispose();
  }

  Future<void> _handlePaste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.isNotEmpty) {
      setState(() {
        _textController.text = data.text!;
      });
    }
  }

  void _handleClear() {
    setState(() {
      _textController.clear();
      _errorMessage = null;
    });
  }

  Future<void> _handleSubmit() async {
    if (_isLoading) return;
    final text = _textController.text.trim();
    if (text.length < minCharLimit) {
      setState(() {
        _errorMessage = 'Please enter at least $minCharLimit characters to verify.';
      });
      return;
    }

    if (text.length > maxCharLimit) {
      setState(() {
        _errorMessage = 'Input exceeds the maximum length of $maxCharLimit characters.';
      });
      return;
    }

    final isOnline = ref.read(isOnlineProvider);
    if (!isOnline) {
      setState(() {
        _errorMessage = "Cannot submit while offline. Please connect to the internet.";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final repository = ref.read(verificationRepositoryProvider);
      final response = await repository.submitVerification(
        text: text,
        title: _titleController.text.trim().isEmpty ? null : _titleController.text.trim(),
        context: _contextController.text.trim().isEmpty ? null : _contextController.text.trim(),
      );

      if (mounted) {
        context.push('${RoutePaths.progress}/${response.jobId}?verificationId=${response.verificationId}');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '').replaceAll('ServerException: ', '');
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOnline = ref.watch(isOnlineProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final charCount = _textController.text.length;
    final isValidLength = charCount >= minCharLimit && charCount <= maxCharLimit;
    final progressFraction = (charCount / maxCharLimit).clamp(0.0, 1.0);

    final canSubmit = !_isLoading && isValidLength && isOnline;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify AI Response'),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: AppBackground()),
          SafeArea(
            child: Column(
              children: [
                const OfflineBannerWidget(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Calm inline offline banner if offline
                        if (!isOnline) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF281C10) : const Color(0xFFFFF8ED),
                              borderRadius: BorderRadius.circular(AppTokens.radius14),
                              border: Border.all(
                                color: AppTokens.verdictAmber.withValues(alpha: 0.4),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.wifi_off_rounded, color: AppTokens.verdictAmber, size: 18),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'You are currently offline. Verification requires an active network connection.',
                                    style: TextStyle(
                                      color: Color(0xFFB45309),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Main Editor Card
                        Container(
                          padding: const EdgeInsets.all(AppTokens.space16),
                          decoration: BoxDecoration(
                            color: isDark ? AppTokens.surfaceDark : Colors.white,
                            borderRadius: BorderRadius.circular(AppTokens.radius20),
                            border: Border.all(
                              color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                            ),
                            boxShadow: isDark ? AppTokens.elevationL1Dark : AppTokens.elevationL1Light,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Top Action Header: Paste and Clear buttons
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.edit_note_rounded,
                                        size: 20,
                                        color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                                      ),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'INPUT TEXT',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.1,
                                          color: AppTokens.textMutedLight,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      if (charCount > 0)
                                        IconButton(
                                          icon: const Icon(Icons.clear_rounded, size: 18),
                                          tooltip: 'Clear input',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: !_isLoading ? _handleClear : null,
                                        ),
                                      TextButton.icon(
                                        onPressed: !_isLoading ? _handlePaste : null,
                                        icon: const Icon(Icons.content_paste_rounded, size: 15),
                                        label: const Text('Paste', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          foregroundColor: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // Text input field
                              TextField(
                                key: const Key('verify_input_field'),
                                controller: _textController,
                                maxLines: 8,
                                maxLength: maxCharLimit,
                                enabled: !_isLoading,
                                onChanged: (_) => setState(() {}),
                                style: const TextStyle(fontSize: 14, height: 1.5),
                                decoration: InputDecoration(
                                  hintText: 'Paste the text, claims, or AI response here to corroborate...',
                                  hintStyle: TextStyle(
                                    color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                                    fontSize: 14,
                                  ),
                                  filled: true,
                                  fillColor: isDark ? const Color(0xFF0F121F) : const Color(0xFFF9F8FD),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(AppTokens.radius14),
                                    borderSide: BorderSide(
                                      color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(AppTokens.radius14),
                                    borderSide: BorderSide(
                                      color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(AppTokens.radius14),
                                    borderSide: BorderSide(
                                      color: isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo,
                                      width: 1.8,
                                    ),
                                  ),
                                  counter: const SizedBox.shrink(),
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Character progress ring & count
                              Row(
                                children: [
                                  SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      value: progressFraction,
                                      strokeWidth: 2.8,
                                      backgroundColor: isDark ? const Color(0xFF1E2438) : const Color(0xFFEDEBF5),
                                      color: charCount < minCharLimit
                                          ? (isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight)
                                          : (charCount > maxCharLimit
                                              ? AppTokens.verdictRed
                                              : (isDark ? AppTokens.brandIndigoLight : AppTokens.brandIndigo)),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '$charCount / $maxCharLimit chars (min $minCharLimit)',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: charCount < minCharLimit
                                            ? (isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight)
                                            : (charCount > maxCharLimit
                                                ? AppTokens.verdictRed
                                                : (isDark ? AppTokens.textSecondaryDark : AppTokens.textSecondaryLight)),
                                      ),
                                    ),
                                  ),
                                  if (isValidLength)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppTokens.verdictGreen.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Text(
                                        'READY',
                                        style: TextStyle(
                                          color: AppTokens.verdictGreen,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Advanced optional parameters card
                        Material(
                          color: isDark ? AppTokens.surfaceDark : Colors.white,
                          borderRadius: BorderRadius.circular(AppTokens.radius16),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(AppTokens.radius16),
                              border: Border.all(
                                color: isDark ? AppTokens.borderDark : AppTokens.borderLight,
                              ),
                            ),
                            child: Theme(
                              data: theme.copyWith(dividerColor: Colors.transparent),
                              child: ExpansionTile(
                              initiallyExpanded: _showAdvanced,
                              onExpansionChanged: (val) => setState(() => _showAdvanced = val),
                              leading: Icon(
                                Icons.tune_rounded,
                                size: 18,
                                color: isDark ? AppTokens.textMutedDark : AppTokens.textMutedLight,
                              ),
                              title: const Text(
                                'Optional Title & Context',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                  child: Column(
                                    children: [
                                      TextField(
                                        controller: _titleController,
                                        maxLength: 200,
                                        enabled: !_isLoading,
                                        decoration: InputDecoration(
                                          labelText: 'Topic / Headline Title',
                                          hintText: 'e.g. Quantum Computing Article Review',
                                          filled: true,
                                          fillColor: isDark ? const Color(0xFF0F121F) : const Color(0xFFF9F8FD),
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTokens.radius12)),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      TextField(
                                        controller: _contextController,
                                        maxLines: 3,
                                        maxLength: 5000,
                                        enabled: !_isLoading,
                                        decoration: InputDecoration(
                                          labelText: 'Surrounding Prompt / Context',
                                          hintText: 'e.g. Prompt used: "Explain boiling point altitude physics"',
                                          filled: true,
                                          fillColor: isDark ? const Color(0xFF0F121F) : const Color(0xFFF9F8FD),
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTokens.radius12)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                        if (_errorMessage != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppTokens.verdictRed.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppTokens.radius12),
                              border: Border.all(color: AppTokens.verdictRed.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline_rounded, color: AppTokens.verdictRed, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _errorMessage!,
                                    style: const TextStyle(
                                      color: AppTokens.verdictRed,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 24),

                        // Gradient "Verify response" button
                        Container(
                          height: 52,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: canSubmit ? AppTokens.primaryGradient : null,
                            color: canSubmit
                                ? null
                                : (isDark ? const Color(0xFF1E2438) : const Color(0xFFEDEBF5)),
                            borderRadius: BorderRadius.circular(AppTokens.radius14),
                            boxShadow: canSubmit ? AppTokens.indigoGlowShadow : null,
                          ),
                          child: FilledButton.icon(
                            key: const Key('verify_submit_button'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              disabledBackgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppTokens.radius14),
                              ),
                            ),
                            onPressed: canSubmit ? _handleSubmit : null,
                            icon: _isLoading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : Icon(
                                    Icons.fact_check_rounded,
                                    color: canSubmit
                                        ? Colors.white
                                        : (isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8)),
                                  ),
                            label: Text(
                              _isLoading
                                  ? 'Initiating Verification...'
                                  : (!isOnline ? 'Offline - Connect to Verify' : 'Verify response'),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: canSubmit
                                    ? Colors.white
                                    : (isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
