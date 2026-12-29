import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:veritas/core/errors/exceptions.dart';
import 'package:veritas/core/theme/verdict_colors.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/shared/widgets/offline_banner.dart';

class CitationVerifyScreen extends ConsumerStatefulWidget {
  final String? initialClaim;
  final String? initialCitation;

  const CitationVerifyScreen({
    super.key,
    this.initialClaim,
    this.initialCitation,
  });

  @override
  ConsumerState<CitationVerifyScreen> createState() => _CitationVerifyScreenState();
}

class _CitationVerifyScreenState extends ConsumerState<CitationVerifyScreen> {
  final _claimController = TextEditingController();
  final _citationController = TextEditingController();
  final _doiController = TextEditingController();
  final _urlController = TextEditingController();
  final _contextController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;
  CitationVerificationResult? _result;

  @override
  void initState() {
    super.initState();
    if (widget.initialClaim != null) _claimController.text = widget.initialClaim!;
    if (widget.initialCitation != null) _citationController.text = widget.initialCitation!;
  }

  @override
  void dispose() {
    _claimController.dispose();
    _citationController.dispose();
    _doiController.dispose();
    _urlController.dispose();
    _contextController.dispose();
    super.dispose();
  }

  Future<void> _openSourceUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _verifyCitation() async {
    if (_isLoading) return;
    final claim = _claimController.text.trim();
    final citation = _citationController.text.trim();
    final doi = _doiController.text.trim();
    final url = _urlController.text.trim();

    if (claim.isEmpty || (citation.isEmpty && doi.isEmpty && url.isEmpty)) {
      setState(() {
        _errorMessage = 'Please provide a claim and at least a DOI, URL, or citation text.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final repo = ref.read(verificationRepositoryProvider);
      final combined = [citation, doi, url].where((e) => e.isNotEmpty).join(' | ');
      final res = await repo.verifyCitation(
        claim: claim,
        citation: combined,
        context: _contextController.text.trim().isEmpty ? null : _contextController.text.trim(),
      );

      setState(() {
        _result = res;
      });
    } on AppException catch (e) {
      setState(() {
        _errorMessage = e.message;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Citation verification failed: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Color _getVerdictColor(String verdict, VerdictColors colors) {
    switch (verdict.toUpperCase()) {
      case 'CITATION_SUPPORTS':
        return colors.supported;
      case 'CITATION_PARTIALLY_SUPPORTS':
        return const Color(0xFFF59E0B);
      case 'CITATION_DOES_NOT_SUPPORT':
        return colors.contradicted;
      case 'SOURCE_UNAVAILABLE':
      default:
        return colors.unsupported;
    }
  }

  Color _getVerdictContainerColor(String verdict, VerdictColors colors) {
    switch (verdict.toUpperCase()) {
      case 'CITATION_SUPPORTS':
        return colors.supportedContainer;
      case 'CITATION_PARTIALLY_SUPPORTS':
        return const Color(0xFFFEF3C7);
      case 'CITATION_DOES_NOT_SUPPORT':
        return colors.contradictedContainer;
      case 'SOURCE_UNAVAILABLE':
      default:
        return colors.unsupportedContainer;
    }
  }

  String _formatVerdictLabel(String verdict, [String? detailedStatus]) {
    if ((detailedStatus ?? '').toUpperCase() == 'CITATION_CONTRADICTS') {
      return 'CITATION CONTRADICTS CLAIM';
    }
    if ((detailedStatus ?? '').toUpperCase() == 'BOT_CHALLENGE') {
      return 'BOT CHALLENGE BLOCKED';
    }
    if ((detailedStatus ?? '').toUpperCase() == 'SOURCE_PENDING') {
      return 'SOURCE PENDING (HTTP 202)';
    }
    if ((detailedStatus ?? '').toUpperCase() == 'RESOURCE_NOT_FOUND') {
      return 'SOURCE NOT FOUND (404)';
    }
    if ((detailedStatus ?? '').toUpperCase() == 'RATE_LIMITED') {
      return 'RATE LIMITED (429)';
    }
    if ((detailedStatus ?? '').toUpperCase() == 'METADATA_ONLY') {
      return 'METADATA ONLY (NO FULL TEXT)';
    }
    switch (verdict.toUpperCase()) {
      case 'CITATION_SUPPORTS':
        return 'CITATION SUPPORTS CLAIM';
      case 'CITATION_PARTIALLY_SUPPORTS':
        return 'INSUFFICIENT EVIDENCE';
      case 'CITATION_DOES_NOT_SUPPORT':
        return 'CITATION DOES NOT SUPPORT';
      case 'SOURCE_UNAVAILABLE':
      default:
        return 'SOURCE UNAVAILABLE';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final verdictColors = context.verdictColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify Citation'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const OfflineBannerWidget(),
              const SizedBox(height: 8),

              // Header Explanation
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF0D9488).withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.menu_book_rounded,
                        color: Color(0xFF0D9488),
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Direct Citation Corroboration',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Compare a single claim directly against a specific URL, DOI paper, or cited passage.',
                            style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.3),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Error Banner
              if (_errorMessage != null) ...[
                Container(
                  key: const Key('citation_error_banner'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: Color(0xFFEF4444), fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 1. Claim Input
              TextFormField(
                key: const Key('citation_claim_field'),
                controller: _claimController,
                maxLines: 3,
                minLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Factual Claim to Check',
                  hintText: 'e.g. mRNA vaccines reduce severe hospitalization risk by over 90%.',
                  prefixIcon: Icon(Icons.format_quote_rounded),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),

              // 2. Citation Input (URL / DOI / Text)
              TextFormField(
                key: const Key('citation_source_field'),
                controller: _citationController,
                maxLines: 3,
                minLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Citation (URL, DOI, or Text Excerpt)',
                  hintText: 'e.g. 10.1056/NEJMoa2034577 or https://www.nature.com/articles/... or quote excerpt',
                  prefixIcon: Icon(Icons.link_rounded),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),

              // 2b. Optional Explicit DOI & URL Inputs (responsive: stack vertically on narrow screens)
              LayoutBuilder(
                builder: (context, constraints) {
                  final doiField = TextFormField(
                    key: const Key('citation_doi_field'),
                    controller: _doiController,
                    decoration: const InputDecoration(
                      labelText: 'DOI (Optional)',
                      hintText: '10.1088/...',
                      border: OutlineInputBorder(),
                    ),
                  );
                  final urlField = TextFormField(
                    key: const Key('citation_url_field'),
                    controller: _urlController,
                    decoration: const InputDecoration(
                      labelText: 'Source URL (Optional)',
                      hintText: 'https://...',
                      border: OutlineInputBorder(),
                    ),
                  );
                  if (constraints.maxWidth < 480) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        doiField,
                        const SizedBox(height: 12),
                        urlField,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: doiField),
                      const SizedBox(width: 12),
                      Expanded(child: urlField),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

              // 3. Optional Context
              TextFormField(
                key: const Key('citation_context_field'),
                controller: _contextController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Additional Context (Optional)',
                  hintText: 'e.g. Evaluation of clinical trial Phase 3 results',
                  prefixIcon: Icon(Icons.info_outline_rounded),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),

              // Verify CTA
              ElevatedButton.icon(
                key: const Key('submit_citation_button'),
                onPressed: _isLoading ? null : _verifyCitation,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_circle_outline_rounded),
                label: Text(
                  _isLoading ? 'Fetching & Analyzing Citation...' : 'Verify Citation',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),

              // Result Card
              if (_result != null) ...[
                const SizedBox(height: 28),
                const Divider(),
                const SizedBox(height: 16),

                Container(
                  key: const Key('citation_result_card'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _getVerdictColor(_result!.verdict, verdictColors).withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Verdict & Confidence Badges (wraps cleanly on narrow screens)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: _getVerdictContainerColor(_result!.verdict, verdictColors),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _formatVerdictLabel(_result!.verdict, _result!.detailedStatus),
                              key: const Key('citation_verdict_badge'),
                              softWrap: true,
                              style: TextStyle(
                                color: _getVerdictColor(_result!.verdict, verdictColors),
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              (_result!.verdict == 'SOURCE_UNAVAILABLE' ||
                                      _result!.detailedStatus == 'METADATA_ONLY' ||
                                      _result!.detailedStatus == 'BOT_CHALLENGE')
                                  ? _result!.detailedStatus.replaceAll('_', ' ')
                                  : 'Confidence: ${(_result!.confidenceScore * 100).toInt()}%',
                              key: const Key('citation_confidence_badge'),
                              softWrap: true,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // SSRF Alert
                      if (_result!.isSsrfBlocked) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.security_rounded, color: Color(0xFFEF4444), size: 20),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Security Warning: Private or loopback IP address blocked by SSRF protection.',
                                  style: TextStyle(fontSize: 12, color: Color(0xFFEF4444), fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Explanation
                      const Text(
                        'ANALYSIS & EXPLANATION',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 1),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: double.infinity,
                        child: Text(
                          _result!.explanation,
                          softWrap: true,
                          style: const TextStyle(fontSize: 14, height: 1.4, fontWeight: FontWeight.w500),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Verbatim Quote
                      if (_result!.extractedQuote != null) ...[
                        const Text(
                          'EXTRACTED CITATION EVIDENCE',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 1),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.format_quote_rounded, size: 20, color: Color(0xFF0D9488)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _result!.extractedQuote!,
                                  softWrap: true,
                                  style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic, height: 1.35),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Source Metadata & Clickable URL
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(Icons.source_rounded, size: 16, color: theme.colorScheme.primary),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${_result!.sourceType} • ${_result!.sourceTitle ?? _result!.resolvedSourceUrl ?? "Verified Citation"} (${_result!.accessStatus})',
                              softWrap: true,
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                            ),
                          ),
                        ],
                      ),
                      if (_result!.sourceAuthors.isNotEmpty || _result!.journal != null || _result!.publishedDate != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          [
                            if (_result!.sourceAuthors.isNotEmpty) _result!.sourceAuthors.take(3).join(', '),
                            if (_result!.journal != null) _result!.journal!,
                            if (_result!.publishedDate != null) _result!.publishedDate!,
                          ].join(' • '),
                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ],
                      if (_result!.limitations != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _result!.limitations!,
                          style: const TextStyle(fontSize: 11, color: Color(0xFFB45309)),
                        ),
                      ],
                      if (_result!.resolvedSourceUrl != null && _result!.resolvedSourceUrl!.startsWith('http')) ...[
                        const SizedBox(height: 10),
                        TextButton.icon(
                          key: const Key('citation_open_source_button'),
                          onPressed: () => _openSourceUrl(_result!.resolvedSourceUrl!),
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: const Text('Open Original Source'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
