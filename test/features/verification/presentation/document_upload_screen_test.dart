import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/core/network/connectivity_service.dart';
import 'package:veritas/core/theme/app_theme.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/features/verification/presentation/screens/document_upload_screen.dart';

class FakeVerificationRepository implements VerificationRepository {
  bool uploadDocumentCalled = false;
  String? lastFilename;
  List<int>? lastBytes;
  String? lastTitle;

  @override
  Future<VerificationSubmissionResponse> uploadDocument({
    required String filename,
    required List<int> bytes,
    String? title,
    String? context,
  }) async {
    uploadDocumentCalled = true;
    lastFilename = filename;
    lastBytes = bytes;
    lastTitle = title;
    return const VerificationSubmissionResponse(
      verificationId: 'v-doc-123',
      jobId: 'job-doc-123',
    );
  }

  @override
  Future<ScreenshotOcrResult> extractScreenshotOcr({
    required String filename,
    required List<int> bytes,
  }) async {
    return const ScreenshotOcrResult(
      extractedText: 'Sample extracted text from OCR',
      confidence: 0.95,
      wordCount: 5,
      language: 'en',
    );
  }

  @override
  Future<VerificationSubmissionResponse> submitVerification({
    required String text,
    String? title,
    String? context,
    String type = 'text',
  }) async {
    return const VerificationSubmissionResponse(
      verificationId: 'v-text-123',
      jobId: 'job-text-123',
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
  testWidgets('DocumentUploadScreen renders pick button and disabled verify button initially',
      (WidgetTester tester) async {
    final fakeRepo = FakeVerificationRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isOnlineProvider.overrideWithValue(true),
          verificationRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const DocumentUploadScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Verify Document'), findsWidgets);
    expect(find.byKey(const Key('pick_document_button')), findsOneWidget);
    expect(find.byKey(const Key('document_title_field')), findsOneWidget);
    expect(find.byKey(const Key('document_context_field')), findsOneWidget);

    final submitFinder = find.byKey(const Key('submit_document_button'));
    expect(submitFinder, findsOneWidget);

    // Initial state: no file selected -> button disabled
    final button = tester.widget<ElevatedButton>(submitFinder);
    expect(button.onPressed, isNull);
  });
}
