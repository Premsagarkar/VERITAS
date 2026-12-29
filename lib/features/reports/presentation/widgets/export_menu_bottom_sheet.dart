import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/features/reports/data/reports_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';

class ExportMenuBottomSheet extends ConsumerStatefulWidget {
  final VerificationDetail verification;

  const ExportMenuBottomSheet({
    super.key,
    required this.verification,
  });

  static Future<void> show(BuildContext context, VerificationDetail verification) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ExportMenuBottomSheet(verification: verification),
    );
  }

  @override
  ConsumerState<ExportMenuBottomSheet> createState() => _ExportMenuBottomSheetState();
}

class _ExportMenuBottomSheetState extends ConsumerState<ExportMenuBottomSheet> {
  bool _isProcessing = false;
  String? _statusMessage;
  String? _errorMessage;

  Future<void> _handleDownloadPdf() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'Generating and downloading PDF report...';
      _errorMessage = null;
    });

    try {
      final repo = ref.read(reportsRepositoryProvider);
      final bytes = await repo.downloadPdfReport(widget.verification.id);
      final filename = 'veritas_report_${widget.verification.id.substring(0, 8)}.pdf';
      final path = await repo.saveReportToDevice(filename, bytes);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF Report saved to: $path'),
            backgroundColor: const Color(0xFF0D9488),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _handleSharePdf() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'Preparing PDF for sharing...';
      _errorMessage = null;
    });

    try {
      final repo = ref.read(reportsRepositoryProvider);
      final bytes = await repo.downloadPdfReport(widget.verification.id);
      final filename = 'veritas_report_${widget.verification.id.substring(0, 8)}.pdf';
      final path = await repo.saveReportToDevice(filename, bytes);

      if (mounted) {
        Navigator.pop(context);
        await repo.shareReportFile(
          path,
          text: 'VERITAS Verification Report for: "${widget.verification.title ?? widget.verification.text}"',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _handleShareJson() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'Exporting JSON structure...';
      _errorMessage = null;
    });

    try {
      final repo = ref.read(reportsRepositoryProvider);
      final jsonMap = await repo.exportJsonReport(widget.verification.id);
      final formattedJson = const JsonEncoder.withIndent('  ').convert(jsonMap);

      if (mounted) {
        Navigator.pop(context);
        await repo.shareText(
          formattedJson,
          subject: 'VERITAS Report JSON - ${widget.verification.id.substring(0, 8)}',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _handleExportCsv() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'Exporting CSV data...';
      _errorMessage = null;
    });

    try {
      final repo = ref.read(reportsRepositoryProvider);
      final csvText = await repo.exportCsvReport(widget.verification.id);
      final filename = 'veritas_report_${widget.verification.id.substring(0, 8)}.csv';
      final bytes = utf8.encode(csvText);
      final path = await repo.saveReportToDevice(filename, bytes);

      if (mounted) {
        Navigator.pop(context);
        await repo.shareReportFile(
          path,
          text: 'VERITAS Claims CSV Data - ${widget.verification.id.substring(0, 8)}',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _handleShareSummary() async {
    final v = widget.verification;
    final buffer = StringBuffer();
    buffer.writeln('VERITAS Verification Report');
    buffer.writeln('---------------------------');
    buffer.writeln('Title: ${v.title ?? "Analyzed Text"}');
    buffer.writeln('Overall Verdict: ${(v.verdict ?? "UNSUPPORTED").toUpperCase()}');
    buffer.writeln('Confidence: ${((v.confidenceScore ?? 0.0) * 100).toInt()}%');
    buffer.writeln('Evidence Coverage: ${v.evidenceCoverage.toInt()}%');
    buffer.writeln('Claims breakdown: ${v.supportedCount} Supported, ${v.contradictedCount} Contradicted, ${v.unsupportedCount} Unsupported');
    buffer.writeln();
    buffer.writeln('Claims:');
    for (final c in v.claims) {
      buffer.writeln('• [${c.verdict.toUpperCase()}] ${c.resolvedClaim}');
    }
    buffer.writeln();
    buffer.writeln('Verified via VERITAS • Multi-source Evidence Corroboration');

    final repo = ref.read(reportsRepositoryProvider);
    Navigator.pop(context);
    await repo.shareText(buffer.toString(), subject: 'VERITAS Summary Report');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.ios_share_rounded, color: Color(0xFF0D9488), size: 22),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Export & Share Report',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (_isProcessing) ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF0D9488)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      _statusMessage ?? 'Processing export...',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(fontSize: 12, color: Colors.red),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Export Options List
          _buildExportTile(
            key: const Key('export_download_pdf_button'),
            icon: Icons.picture_as_pdf_rounded,
            title: 'Download PDF Report',
            subtitle: 'Professional multi-page verification certificate & citations',
            color: const Color(0xFFE11D48),
            onTap: _isProcessing ? null : _handleDownloadPdf,
          ),
          _buildExportTile(
            key: const Key('export_share_pdf_button'),
            icon: Icons.share_rounded,
            title: 'Share PDF via Share Sheet',
            subtitle: 'Send complete PDF document to apps, email, or contacts',
            color: const Color(0xFF0D9488),
            onTap: _isProcessing ? null : _handleSharePdf,
          ),
          _buildExportTile(
            key: const Key('export_share_summary_button'),
            icon: Icons.text_snippet_outlined,
            title: 'Share Plain Text Summary',
            subtitle: 'Quick text breakdown of verdict, confidence, and claims',
            color: const Color(0xFF6366F1),
            onTap: _isProcessing ? null : _handleShareSummary,
          ),
          _buildExportTile(
            key: const Key('export_json_button'),
            icon: Icons.data_object_rounded,
            title: 'Export Structured JSON',
            subtitle: 'Full machine-readable API payload with subcollections',
            color: const Color(0xFF0284C7),
            onTap: _isProcessing ? null : _handleShareJson,
          ),
          _buildExportTile(
            key: const Key('export_csv_button'),
            icon: Icons.table_chart_outlined,
            title: 'Export Claims CSV',
            subtitle: 'Spreadsheet tabular format with formula injection protection',
            color: const Color(0xFF16A34A),
            onTap: _isProcessing ? null : _handleExportCsv,
          ),
        ],
      ),
    );
  }

  Widget _buildExportTile({
    Key? key,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    VoidCallback? onTap,
  }) {
    return ListTile(
      key: key,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 22),
      ),
      title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Color(0xFF94A3B8)),
      onTap: onTap,
    );
  }
}
