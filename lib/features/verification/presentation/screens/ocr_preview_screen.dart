import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:veritas/core/errors/exceptions.dart';
import 'package:veritas/core/routing/route_paths.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/shared/widgets/offline_banner.dart';

class OcrPreviewScreen extends ConsumerStatefulWidget {
  final String? initialText;
  final String? imageName;
  final Uint8List? imageBytes;

  const OcrPreviewScreen({
    super.key,
    this.initialText,
    this.imageName,
    this.imageBytes,
  });

  @override
  ConsumerState<OcrPreviewScreen> createState() => _OcrPreviewScreenState();
}

class _OcrPreviewScreenState extends ConsumerState<OcrPreviewScreen> {
  final _picker = ImagePicker();
  final _textController = TextEditingController();
  final _titleController = TextEditingController();

  Uint8List? _imageBytes;
  String? _imageName;
  bool _isExtracting = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  double _ocrConfidence = 0.0;
  int _blockCount = 0;
  List<String> _ocrWarnings = const [];
  List<String> _integrityIndicators = const [];
  int _charCount = 0;
  int _wordCount = 0;

  @override
  void initState() {
    super.initState();
    _imageBytes = widget.imageBytes;
    _imageName = widget.imageName;
    if (widget.initialText != null) {
      _textController.text = widget.initialText!;
      _updateCounts(widget.initialText!);
    }

    _textController.addListener(() {
      _updateCounts(_textController.text);
    });

    if (_imageBytes == null && widget.initialText == null) {
      // Auto-trigger picker on fresh screen opening
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _pickImage(ImageSource.gallery);
      });
    }
  }

  void _updateCounts(String text) {
    setState(() {
      _charCount = text.length;
      _wordCount = text.trim().isEmpty ? 0 : text.trim().split(RegExp(r'\s+')).length;
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    setState(() {
      _errorMessage = null;
    });

    try {
      final picked = await _picker.pickImage(source: source);
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        setState(() {
          _imageBytes = bytes;
          _imageName = picked.name;
          if (_titleController.text.trim().isEmpty) {
            _titleController.text = picked.name.split('.').first;
          }
        });
        await _performOcr(picked.name, bytes);
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to pick image: $e';
      });
    }
  }

  Future<void> _performOcr(String filename, Uint8List bytes) async {
    setState(() {
      _isExtracting = true;
      _errorMessage = null;
    });

    try {
      final repo = ref.read(verificationRepositoryProvider);
      final result = await repo.extractScreenshotOcr(
        filename: filename,
        bytes: bytes,
      );

      setState(() {
        _textController.text = result.extractedText;
        _ocrConfidence = result.confidence;
        _blockCount = result.blocks.length;
        _ocrWarnings = result.warnings;
        final rawInd = result.integrityAnalysis?['indicators'] as List<dynamic>? ?? const [];
        _integrityIndicators = rawInd.map((e) => e.toString()).toList();
        _updateCounts(result.extractedText);
      });
    } on AppException catch (e) {
      setState(() {
        _errorMessage = e.message;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'OCR extraction failed: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isExtracting = false;
        });
      }
    }
  }

  Future<void> _submitForVerification() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() {
        _errorMessage = 'Please review and provide extracted text to verify.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final repo = ref.read(verificationRepositoryProvider);
      final response = await repo.submitVerification(
        text: text,
        title: _titleController.text.trim().isEmpty ? null : _titleController.text.trim(),
        type: 'screenshot',
      );

      if (mounted) {
        context.push(
          '${RoutePaths.progress}/${response.jobId}?verificationId=${response.verificationId}',
        );
      }
    } on AppException catch (e) {
      setState(() {
        _errorMessage = e.message;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Verification submission failed: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Screenshot Fact-Check'),
        actions: [
          IconButton(
            key: const Key('ocr_gallery_pick_button'),
            icon: const Icon(Icons.photo_library_outlined),
            tooltip: 'Pick from Gallery',
            onPressed: (_isExtracting || _isSubmitting)
                ? null
                : () => _pickImage(ImageSource.gallery),
          ),
          IconButton(
            key: const Key('ocr_camera_pick_button'),
            icon: const Icon(Icons.camera_alt_outlined),
            tooltip: 'Take Photo',
            onPressed: (_isExtracting || _isSubmitting)
                ? null
                : () => _pickImage(ImageSource.camera),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const OfflineBannerWidget(),
              const SizedBox(height: 8),

              // Header Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEC4899).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFEC4899).withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEC4899).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.image_search_rounded,
                        color: Color(0xFFEC4899),
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Review Extracted Text',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Edit OCR results to correct misread words before submitting for verification.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Error Banner
              if (_errorMessage != null) ...[
                Container(
                  key: const Key('ocr_error_banner'),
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
                          style: const TextStyle(
                            color: Color(0xFFEF4444),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Image Thumbnail / Selection Bar
              if (_imageBytes != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          _imageBytes!,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _imageName ?? 'Selected Screenshot',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _isExtracting
                                  ? 'Extracting text via OCR...'
                                  : 'OCR Confidence: ${(_ocrConfidence * 100).toStringAsFixed(0)}% • $_blockCount regions',
                              style: TextStyle(
                                fontSize: 11,
                                color: _isExtracting ? const Color(0xFFEC4899) : const Color(0xFF64748B),
                                fontWeight: _isExtracting ? FontWeight.w700 : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_isExtracting)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFEC4899)),
                        )
                      else
                        TextButton(
                          key: const Key('ocr_re_extract_button'),
                          onPressed: () => _performOcr(_imageName ?? 'screenshot.png', _imageBytes!),
                          child: const Text('Re-run', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                    ],
                  ),
                )
              else
                OutlinedButton.icon(
                  key: const Key('ocr_select_image_button'),
                  onPressed: () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.add_photo_alternate_rounded),
                  label: const Text('Select Screenshot or Photo'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              if (_ocrWarnings.isNotEmpty || _integrityIndicators.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  key: const Key('ocr_warnings_banner'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final w in _ocrWarnings)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text('• $w', style: const TextStyle(fontSize: 12, color: Color(0xFFB45309))),
                        ),
                      for (final ind in _integrityIndicators)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• Experimental metadata note: $ind',
                            style: const TextStyle(fontSize: 12, color: Color(0xFFB45309)),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Title Field
              TextFormField(
                key: const Key('ocr_title_field'),
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Screenshot Title (Optional)',
                  hintText: 'e.g. Viral Social Media Post on Vaccinations',
                  prefixIcon: Icon(Icons.title_rounded),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),

              // Extracted Text Editable Area
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'EDIT EXTRACTED TEXT',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: Color(0xFFEC4899),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$_wordCount words • $_charCount chars',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),

              TextFormField(
                key: const Key('ocr_text_input_field'),
                controller: _textController,
                maxLines: 10,
                minLines: 5,
                decoration: InputDecoration(
                  hintText: 'Extracted text will appear here. You can edit, clean up, or add context.',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 24),

              // Verify CTA Button
              ElevatedButton.icon(
                key: const Key('ocr_verify_button'),
                onPressed: (_isSubmitting || _isExtracting || _textController.text.trim().isEmpty)
                    ? null
                    : _submitForVerification,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFEC4899),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.verified_rounded),
                label: Text(
                  _isSubmitting ? 'Starting Fact-Check Pipeline...' : 'Verify Extracted Claims',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
