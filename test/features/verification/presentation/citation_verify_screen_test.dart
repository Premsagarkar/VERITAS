import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/core/network/connectivity_service.dart';
import 'package:veritas/core/theme/app_theme.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/features/verification/presentation/screens/citation_verify_screen.dart';

class FakeCitationVerificationRepository implements VerificationRepository {
  bool verifyCitationCalled = false;
  String? lastClaim;
  String? lastCitation;

  @override
  Future<CitationVerificationResult> verifyCitation({
    required String claim,
    required String citation,
    String? context,
  }) async {
    verifyCitationCalled = true;
    lastClaim = claim;
    lastCitation = citation;

    return CitationVerificationResult(
      verdict: 'CITATION_SUPPORTS',
      confidenceScore: 0.96,
      claim: claim,
      citation: citation,
      resolvedSourceUrl: 'https://doi.org/10.1038/s41586-021-03819-2',
      sourceTitle: 'Nature Scientific Article',
      extractedQuote: 'The experimental results confirmed polynomial quantum speedup.',
      quoteValid: true,
      explanation: 'The paper directly corroborates the quantum speedup claim.',
      stance: 'supports',
      sourceType: 'Peer-Reviewed / DOI',
    );
  }

  @override
  Future<bool> registerNotificationToken(String token) async => true;

  @override
  Future<bool> sendTestNotification() async => true;

  @override
  Future<Map<String, dynamic>> exportMyData() async => {'userId': 'test-user', 'verifications': []};

  @override
  Future<bool> deleteAccountAndPurgeData() async => true;

  @override
  Future<VerificationSubmissionResponse> submitVerification({
    required String text,
    String? title,
    String? context,
    String type = 'text',
  }) async => throw UnimplementedError();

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
  }) async => throw UnimplementedError();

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
  testWidgets('CitationVerifyScreen evaluates claim against citation and renders result card',
      (WidgetTester tester) async {
    final fakeRepo = FakeCitationVerificationRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isOnlineProvider.overrideWithValue(true),
          verificationRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const CitationVerifyScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Verify Citation'), findsWidgets);
    expect(find.text('Direct Citation Corroboration'), findsOneWidget);

    final claimFinder = find.byKey(const Key('citation_claim_field'));
    final citationFinder = find.byKey(const Key('citation_source_field'));
    final submitFinder = find.byKey(const Key('submit_citation_button'));

    expect(claimFinder, findsOneWidget);
    expect(citationFinder, findsOneWidget);
    expect(submitFinder, findsOneWidget);

    // Enter claim and citation
    await tester.enterText(claimFinder, 'Quantum computers provide polynomial speedup.');
    await tester.enterText(citationFinder, '10.1038/s41586-021-03819-2');
    await tester.pump();

    // Tap verify button
    await tester.tap(submitFinder);
    await tester.pumpAndSettle();

    expect(fakeRepo.verifyCitationCalled, isTrue);
    expect(fakeRepo.lastClaim, 'Quantum computers provide polynomial speedup.');
    expect(fakeRepo.lastCitation, '10.1038/s41586-021-03819-2');

    // Result card assertions
    expect(find.byKey(const Key('citation_result_card')), findsOneWidget);
    expect(find.byKey(const Key('citation_verdict_badge')), findsOneWidget);
    expect(find.text('CITATION SUPPORTS CLAIM'), findsOneWidget);
    expect(find.text('The experimental results confirmed polynomial quantum speedup.'), findsOneWidget);
  });

  testWidgets('CitationVerifyScreen stacks DOI/URL and wraps badges without overflow on narrow screens',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeRepo = _LongContentCitationRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isOnlineProvider.overrideWithValue(true),
          verificationRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const CitationVerifyScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Narrow screen: DOI and Source URL must stack vertically
    final doiRect = tester.getRect(find.byKey(const Key('citation_doi_field')));
    final urlRect = tester.getRect(find.byKey(const Key('citation_url_field')));
    expect(urlRect.top, greaterThanOrEqualTo(doiRect.bottom));
    expect(find.text('DOI (Optional)'), findsOneWidget);
    expect(find.text('Source URL (Optional)'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('citation_claim_field')), 'Test narrow claim.');
    await tester.enterText(find.byKey(const Key('citation_source_field')), 'https://example.org/test');
    await tester.ensureVisible(find.byKey(const Key('submit_citation_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('submit_citation_button')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const Key('citation_result_card')));
    await tester.pumpAndSettle();
    final cardRect = tester.getRect(find.byKey(const Key('citation_result_card')));
    expect(cardRect.left, greaterThanOrEqualTo(0));
    expect(cardRect.right, lessThanOrEqualTo(360));
    expect(find.byKey(const Key('citation_verdict_badge')), findsOneWidget);
    expect(find.byKey(const Key('citation_confidence_badge')), findsOneWidget);
  });

  testWidgets('CitationVerifyScreen places DOI and URL side-by-side on wider screens',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(720, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeRepo = _LongContentCitationRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isOnlineProvider.overrideWithValue(true),
          verificationRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const CitationVerifyScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final doiRect = tester.getRect(find.byKey(const Key('citation_doi_field')));
    final urlRect = tester.getRect(find.byKey(const Key('citation_url_field')));
    expect(doiRect.top, equals(urlRect.top));
    expect(urlRect.left, greaterThan(doiRect.right));
    expect(tester.takeException(), isNull);
  });
}

class _LongContentCitationRepository extends FakeCitationVerificationRepository {
  @override
  Future<CitationVerificationResult> verifyCitation({
    required String claim,
    required String citation,
    String? context,
  }) async {
    return CitationVerificationResult(
      verdict: 'CITATION_DOES_NOT_SUPPORT',
      detailedStatus: 'CITATION_CONTRADICTS',
      confidenceScore: 0.90,
      claim: claim,
      citation: citation,
      resolvedSourceUrl: 'https://www.example.org/history/long-document-overview/',
      sourceTitle: 'Long Historical Overview Document Title That Wraps Cleanly',
      extractedQuote:
          'Partially piloted manually by Armstrong, the Eagle landed in the Sea of Tranquility on July 20, 1969, rather than 1972.',
      quoteValid: true,
      explanation:
          'The cited source contradicts or refutes the claim: The source passage explicitly states the event occurred in 1969 rather than 1972.',
      stance: 'contradicts',
      sourceType: 'Web URL',
      accessStatus: 'OPEN',
    );
  }
}
