import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/core/network/connectivity_service.dart';
import 'package:veritas/core/theme/app_theme.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/features/verification/presentation/screens/ocr_preview_screen.dart';

class FakeOcrVerificationRepository implements VerificationRepository {
  bool submitVerificationCalled = false;
  String? submittedText;
  String? submittedType;

  @override
  Future<VerificationSubmissionResponse> submitVerification({
    required String text,
    String? title,
    String? context,
    String type = 'text',
  }) async {
    submitVerificationCalled = true;
    submittedText = text;
    submittedType = type;
    return const VerificationSubmissionResponse(
      verificationId: 'v-ocr-123',
      jobId: 'job-ocr-123',
    );
  }

  @override
  Future<VerificationSubmissionResponse> uploadDocument({
    required String filename,
    required List<int> bytes,
    String? title,
    String? context,
  }) async => throw UnimplementedError();

  @override
  Future<ScreenshotOcrResult> extractScreenshotOcr({
    required String filename,
    required List<int> bytes,
  }) async {
    return const ScreenshotOcrResult(
      extractedText: 'Extracted OCR content',
      confidence: 0.92,
      wordCount: 3,
      language: 'en',
    );
  }

  @override
  Future<CitationVerificationResult> verifyCitation({
    required String claim,
    required String citation,
    String? context,
  }) async =>
      CitationVerificationResult(
        verdict: 'CITATION_SUPPORTS',
        confidenceScore: 0.95,
        claim: claim,
        citation: citation,
        explanation: 'Supported',
        stance: 'supports',
      );

  @override
  Future<bool> registerNotificationToken(String token) async => true;

  @override
  Future<bool> sendTestNotification() async => true;

  @override
  Future<Map<String, dynamic>> exportMyData() async => {};

  @override
  Future<bool> deleteAccountAndPurgeData() async => true;

  @override
  Future<VerificationDetail> getVerification(String id) async => throw UnimplementedError();

  @override
  Future<PaginatedVerifications> listVerificationsPaginated({
    int limit = 20,
    String? cursor,
    String? q,
    String? verdict,
    String? type,
    String? status,
    String? fromDate,
    String? toDate,
  }) async => throw UnimplementedError();

  @override
  Future<PaginatedVerifications> listSavedVerificationsPaginated({
    int limit = 20,
    String? cursor,
  }) async => throw UnimplementedError();

  @override
  Future<UserAnalytics> getMyAnalytics() async => throw UnimplementedError();

  @override
  Future<List<VerificationDetail>> listVerifications({
    int limit = 20,
    String? cursor,
    String? q,
    String? verdict,
    String? status,
  }) async => [];

  @override
  Future<List<VerificationDetail>> listSavedVerifications({
    int limit = 20,
    String? cursor,
  }) async => [];

  @override
  Future<bool> deleteVerification(String id) async => true;

  @override
  Future<bool> toggleSaveVerification(String id, bool save) async => true;

  @override
  Future<List<ClaimModel>> listClaims(String verificationId) async => [];

  @override
  Future<List<SourceModel>> listSources(String verificationId, {int limit = 10, String? cursor}) async => [];

  @override
  Future<JobProgress> getJobStatus(String jobId) async => throw UnimplementedError();

  @override
  Stream<JobProgress> watchJobStatus(String jobId) => const Stream.empty();
}

void main() {
  testWidgets('OcrPreviewScreen displays initial text, word counter and allows editing',
      (WidgetTester tester) async {
    final fakeRepo = FakeOcrVerificationRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isOnlineProvider.overrideWithValue(true),
          verificationRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const OcrPreviewScreen(
            initialText: 'Quantum computing enables polynomial speedups in factoring.',
            imageName: 'test_screenshot.png',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Screenshot Fact-Check'), findsOneWidget);
    expect(find.text('Review Extracted Text'), findsOneWidget);

    final inputFinder = find.byKey(const Key('ocr_text_input_field'));
    final verifyFinder = find.byKey(const Key('ocr_verify_button'));

    expect(inputFinder, findsOneWidget);
    expect(verifyFinder, findsOneWidget);

    // Initial button state with valid text: enabled
    var button = tester.widget<ElevatedButton>(verifyFinder);
    expect(button.onPressed, isNotNull);

    // Clear text -> verify button should become disabled
    await tester.enterText(inputFinder, '');
    await tester.pump();

    button = tester.widget<ElevatedButton>(verifyFinder);
    expect(button.onPressed, isNull);

    // Enter edited text
    await tester.enterText(inputFinder, 'Updated text for screenshot fact checking.');
    await tester.pump();

    button = tester.widget<ElevatedButton>(verifyFinder);
    expect(button.onPressed, isNotNull);
  });
}
