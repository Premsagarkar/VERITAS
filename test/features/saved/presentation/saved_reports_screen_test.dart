import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/core/theme/app_theme.dart';
import 'package:veritas/features/saved/presentation/screens/saved_reports_screen.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';

class MockSavedVerificationRepository implements VerificationRepository {
  List<VerificationDetail> items;

  MockSavedVerificationRepository({required this.items});

  @override
  Future<PaginatedVerifications> listSavedVerificationsPaginated({int limit = 20, String? cursor}) async {
    return PaginatedVerifications(items: items, hasMore: false, total: items.length);
  }

  @override
  Future<bool> toggleSaveVerification(String id, bool save) async {
    if (!save) {
      items.removeWhere((e) => e.id == id);
    }
    return true;
  }

  @override
  Future<VerificationSubmissionResponse> submitVerification({
    required String text,
    String? title,
    String? context,
    String type = 'text',
  }) async =>
      const VerificationSubmissionResponse(verificationId: 'v-1', jobId: 'j-1');

  @override
  Future<VerificationSubmissionResponse> uploadDocument({
    required String filename,
    required List<int> bytes,
    String? title,
    String? context,
  }) async =>
      const VerificationSubmissionResponse(verificationId: 'v-1', jobId: 'j-1');

  @override
  Future<ScreenshotOcrResult> extractScreenshotOcr({
    required String filename,
    required List<int> bytes,
  }) async =>
      const ScreenshotOcrResult(extractedText: 'text');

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
  Future<VerificationDetail> getVerification(String id) async => items.firstWhere((e) => e.id == id);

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
  }) async =>
      PaginatedVerifications(items: items, hasMore: false, total: items.length);

  @override
  Future<UserAnalytics> getMyAnalytics() async => const UserAnalytics();

  @override
  Future<List<VerificationDetail>> listVerifications({
    int limit = 20,
    String? cursor,
    String? q,
    String? verdict,
    String? status,
  }) async =>
      items;

  @override
  Future<List<VerificationDetail>> listSavedVerifications({int limit = 20, String? cursor}) async =>
      items;

  @override
  Future<bool> deleteVerification(String id) async {
    items.removeWhere((e) => e.id == id);
    return true;
  }

  @override
  Future<List<ClaimModel>> listClaims(String verificationId) async => const [];

  @override
  Future<List<SourceModel>> listSources(String verificationId, {int limit = 10, String? cursor}) async =>
      const [];

  @override
  Future<JobProgress> getJobStatus(String jobId) async =>
      const JobProgress(jobId: 'j-1', status: 'COMPLETED');

  @override
  Stream<JobProgress> watchJobStatus(String jobId) =>
      Stream.value(const JobProgress(jobId: 'j-1', status: 'COMPLETED'));
}

void main() {
  final savedItems = [
    const VerificationDetail(
      id: 'v-saved-1',
      title: 'Global Energy Transition',
      text: 'Renewable energy capacity increased by 50% in 2023.',
      status: 'COMPLETED',
      verdict: 'SUPPORTED',
      confidenceScore: 0.96,
      claimCount: 2,
      evidenceCoverage: 100.0,
      saved: true,
    ),
  ];

  testWidgets('SavedReportsScreen displays saved reports and allows un-saving',
      (WidgetTester tester) async {
    final mockRepo = MockSavedVerificationRepository(items: List.from(savedItems));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          verificationRepositoryProvider.overrideWithValue(mockRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SavedReportsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Title & Card
    expect(find.text('Saved Reports'), findsOneWidget);
    expect(find.text('Global Energy Transition'), findsOneWidget);
    expect(find.text('SUPPORTED'), findsOneWidget);

    // Un-save button
    final unsaveBtn = find.byKey(const Key('unsave_button_v-saved-1'));
    expect(unsaveBtn, findsOneWidget);

    await tester.tap(unsaveBtn);
    await tester.pumpAndSettle();

    // After un-saving, empty state should show
    expect(find.text('No saved reports yet'), findsOneWidget);
  });
}
