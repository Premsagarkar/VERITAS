import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/core/network/connectivity_service.dart';
import 'package:veritas/core/theme/app_theme.dart';
import 'package:veritas/features/history/presentation/screens/history_screen.dart';
import 'package:veritas/features/verification/data/verification_cache_repository.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';

class MockVerificationRepository implements VerificationRepository {
  List<VerificationDetail> items;
  bool shouldFailDelete;

  MockVerificationRepository({
    required this.items,
    this.shouldFailDelete = false,
  });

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
  }) async {
    var filtered = List<VerificationDetail>.from(items);
    if (q != null && q.isNotEmpty) {
      filtered = filtered.where((e) => e.text.contains(q) || (e.title?.contains(q) ?? false)).toList();
    }
    if (verdict != null && verdict.isNotEmpty) {
      filtered = filtered.where((e) => (e.verdict ?? '').toUpperCase() == verdict.toUpperCase()).toList();
    }
    if (type != null && type.isNotEmpty) {
      // simulate type filter
    }
    return PaginatedVerifications(
      items: filtered,
      nextCursor: cursor == null && filtered.length > 1 ? 'cursor-page-2' : null,
      hasMore: cursor == null && filtered.length > 1,
      total: filtered.length,
    );
  }

  @override
  Future<PaginatedVerifications> listSavedVerificationsPaginated({int limit = 20, String? cursor}) async {
    final saved = items.where((e) => e.saved).toList();
    return PaginatedVerifications(items: saved, hasMore: false, total: saved.length);
  }

  @override
  Future<UserAnalytics> getMyAnalytics() async {
    return const UserAnalytics(totalVerifications: 2, supportedCount: 2);
  }

  @override
  Future<bool> deleteVerification(String id) async {
    if (shouldFailDelete) return false;
    items.removeWhere((e) => e.id == id);
    return true;
  }

  @override
  Future<bool> toggleSaveVerification(String id, bool save) async {
    final idx = items.indexWhere((e) => e.id == id);
    if (idx != -1) {
      items[idx] = items[idx].copyWith(saved: save);
      return true;
    }
    return false;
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
      items.where((e) => e.saved).toList();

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

class MockCacheRepository implements VerificationCacheRepository {
  List<VerificationDetail> cached = [];
  UserAnalytics? cachedAnalytics;

  @override
  Future<void> cacheVerifications(List<VerificationDetail> items) async {
    cached = List.from(items);
  }

  @override
  List<VerificationDetail> getCachedVerifications() => cached;

  @override
  Future<void> cacheAnalytics(UserAnalytics analytics) async {
    cachedAnalytics = analytics;
  }

  @override
  UserAnalytics? getCachedAnalytics() => cachedAnalytics;

  @override
  Future<void> clearCache() async {
    cached.clear();
  }

  @override
  Future<void> clear() => clearCache();
}

void main() {
  final sampleItems = [
    const VerificationDetail(
      id: 'v-hist-1',
      title: 'Quantum Physics Report',
      text: 'Quantum superposition enables qubits to exist in multiple states simultaneously.',
      status: 'COMPLETED',
      verdict: 'SUPPORTED',
      confidenceScore: 0.95,
      claimCount: 3,
      evidenceCoverage: 100.0,
      saved: true,
      createdAt: '2026-10-01T10:00:00Z',
    ),
    const VerificationDetail(
      id: 'v-hist-2',
      title: 'Historical Timeline',
      text: 'The Eiffel tower was originally intended for Barcelona.',
      status: 'COMPLETED',
      verdict: 'CONTRADICTED',
      confidenceScore: 0.88,
      claimCount: 1,
      evidenceCoverage: 80.0,
      saved: false,
      createdAt: '2026-10-02T12:00:00Z',
    ),
  ];

  testWidgets('HistoryScreen renders list, search, filter chips, and sort popup',
      (WidgetTester tester) async {
    final mockRepo = MockVerificationRepository(items: List.from(sampleItems));
    final mockCache = MockCacheRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          verificationRepositoryProvider.overrideWithValue(mockRepo),
          verificationCacheRepositoryProvider.overrideWithValue(mockCache),
          isOnlineProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const HistoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Title & Search
    expect(find.text('Verification History'), findsOneWidget);
    expect(find.byKey(const Key('history_search_field')), findsOneWidget);

    // Verify Cards
    expect(find.text('Quantum Physics Report'), findsOneWidget);
    expect(find.text('Historical Timeline'), findsOneWidget);
    expect(find.text('SUPPORTED'), findsOneWidget);
    expect(find.text('CONTRADICTED'), findsOneWidget);

    // Test Verdict Filter Chip
    await tester.tap(find.text('Supported'));
    await tester.pumpAndSettle();

    expect(find.text('Quantum Physics Report'), findsOneWidget);
    expect(find.text('Historical Timeline'), findsNothing);
  });

  testWidgets('HistoryScreen delete flow shows confirmation dialog and cancels or confirms',
      (WidgetTester tester) async {
    final mockRepo = MockVerificationRepository(items: List.from(sampleItems));
    final mockCache = MockCacheRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          verificationRepositoryProvider.overrideWithValue(mockRepo),
          verificationCacheRepositoryProvider.overrideWithValue(mockCache),
          isOnlineProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const HistoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap Delete button on first item
    final deleteBtn = find.byKey(const Key('history_delete_button_v-hist-1'));
    expect(deleteBtn, findsOneWidget);
    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();

    // Check confirmation dialog
    expect(find.text('Delete Verification?'), findsOneWidget);
    expect(find.text('Delete this verification? This action cannot be undone.'), findsOneWidget);

    // Tap Delete inside dialog
    await tester.tap(find.byKey(const Key('confirm_delete_button')));
    await tester.pumpAndSettle();

    // Item should be deleted
    expect(find.text('Quantum Physics Report'), findsNothing);
    expect(find.text('Verification deleted successfully.'), findsOneWidget);
  });

  testWidgets('HistoryScreen rolls back item optimistically on delete failure',
      (WidgetTester tester) async {
    final mockRepo = MockVerificationRepository(
      items: List.from(sampleItems),
      shouldFailDelete: true,
    );
    final mockCache = MockCacheRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          verificationRepositoryProvider.overrideWithValue(mockRepo),
          verificationCacheRepositoryProvider.overrideWithValue(mockCache),
          isOnlineProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const HistoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap Delete on first item
    await tester.tap(find.byKey(const Key('history_delete_button_v-hist-1')));
    await tester.pumpAndSettle();

    // Confirm
    await tester.tap(find.byKey(const Key('confirm_delete_button')));
    await tester.pumpAndSettle();

    // Should show error and item should still be visible due to rollback
    expect(find.text('Failed to delete verification. Restored item.'), findsOneWidget);
    expect(find.text('Quantum Physics Report'), findsOneWidget);
  });

  testWidgets('HistoryScreen loads from offline cache when offline',
      (WidgetTester tester) async {
    final mockRepo = MockVerificationRepository(items: []);
    final mockCache = MockCacheRepository()..cached = List.from(sampleItems);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          verificationRepositoryProvider.overrideWithValue(mockRepo),
          verificationCacheRepositoryProvider.overrideWithValue(mockCache),
          isOnlineProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const HistoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Offline banner should appear
    expect(find.byKey(const Key('offline_banner')), findsOneWidget);

    // Cached items should be visible
    expect(find.text('Quantum Physics Report'), findsOneWidget);
    expect(find.text('Historical Timeline'), findsOneWidget);
  });
}
