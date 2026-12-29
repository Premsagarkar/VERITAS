import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/core/network/connectivity_service.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:veritas/features/history/presentation/screens/history_screen.dart';
import 'package:veritas/features/settings/presentation/screens/settings_screen.dart';
import 'package:veritas/features/verification/data/verification_cache_repository.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/features/verification/presentation/screens/verification_result_screen.dart';

import '../helpers/test_helpers.dart';

class FakeE2EVerificationRepository implements VerificationRepository {
  final List<VerificationDetail> items;

  FakeE2EVerificationRepository({this.items = const []});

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
    return PaginatedVerifications(items: items, hasMore: false, total: items.length);
  }

  @override
  Future<PaginatedVerifications> listSavedVerificationsPaginated({int limit = 20, String? cursor}) async {
    return PaginatedVerifications(items: items, hasMore: false, total: items.length);
  }

  @override
  Future<UserAnalytics> getMyAnalytics() async {
    return const UserAnalytics(totalVerifications: 1, supportedCount: 1);
  }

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
  Future<List<VerificationDetail>> listSavedVerifications({int limit = 20, String? cursor}) async => items;

  @override
  Future<VerificationDetail> getVerification(String id) async {
    return items.firstWhere(
      (e) => e.id == id,
      orElse: () => const VerificationDetail(id: 'default', text: 'Sample text', status: 'COMPLETED'),
    );
  }

  @override
  Future<bool> deleteVerification(String id) async => true;

  @override
  Future<bool> toggleSaveVerification(String id, bool save) async => true;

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
}

class FakeE2ECacheRepository implements VerificationCacheRepository {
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
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VERITAS End-to-End User Flow Integration Tests', () {
    late SharedPreferences prefs;
    late MockAuthRepository mockAuth;
    late FakeE2EVerificationRepository mockRepo;
    late FakeE2ECacheRepository mockCache;

    final sampleDetail = VerificationDetail.fromJson({
      'id': 'ver-e2e-001',
      'text': 'Water boils at 100 degrees Celsius under standard atmospheric pressure.',
      'title': 'Thermal Properties of Water',
      'status': 'COMPLETED',
      'verdict': 'SUPPORTED',
      'confidenceScore': 0.98,
      'evidenceCoverage': 100.0,
      'createdAt': DateTime.now().toIso8601String(),
      'claimCount': 1,
      'claims': [
        {
          'id': 'CLM-001',
          'verificationId': 'ver-e2e-001',
          'originalClaim': 'Water boils at 100 C under standard atmospheric pressure',
          'resolvedClaim': 'Water boils at 100 C under standard atmospheric pressure',
          'verdict': 'SUPPORTED',
          'confidenceScore': 0.98,
          'explanation': 'Confirmed by standard thermodynamic references.',
        },
      ],
      'sources': [
        {
          'id': 'SRC-001',
          'verificationId': 'ver-e2e-001',
          'sourceName': 'CRC Handbook of Chemistry and Physics',
          'url': 'https://en.wikipedia.org/wiki/Water',
          'qualityCategory': 'Scientific Literature',
          'stance': 'SUPPORTS',
        },
      ],
    });

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      prefs = await SharedPreferences.getInstance();
      mockAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'e2e-user-001',
          email: 'researcher@veritas.ai',
          displayName: 'Dr. Veritas',
          isEmailVerified: true,
          isAdmin: false,
        ),
      );
      mockRepo = FakeE2EVerificationRepository(items: [sampleDetail]);
      mockCache = FakeE2ECacheRepository();
    });

    testWidgets('E2E Step 1: Dashboard and History navigation', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        createTestWidget(
          prefs: prefs,
          authRepo: mockAuth,
          overrides: [
            verificationRepositoryProvider.overrideWithValue(mockRepo),
            verificationCacheRepositoryProvider.overrideWithValue(mockCache),
            isOnlineProvider.overrideWithValue(true),
          ],
          child: const MaterialApp(home: DashboardScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dashboard_greeting_text')), findsOneWidget);
      expect(find.textContaining('Dr. Veritas'), findsOneWidget);
      expect(find.byKey(const Key('dashboard_history_button')), findsOneWidget);

      await tester.pumpWidget(
        createTestWidget(
          prefs: prefs,
          authRepo: mockAuth,
          overrides: [
            verificationRepositoryProvider.overrideWithValue(mockRepo),
            verificationCacheRepositoryProvider.overrideWithValue(mockCache),
            isOnlineProvider.overrideWithValue(true),
          ],
          child: const MaterialApp(home: HistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HistoryScreen), findsOneWidget);
    });

    testWidgets('E2E Step 2: Settings and Theme Switching', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        createTestWidget(
          prefs: prefs,
          authRepo: mockAuth,
          overrides: [
            verificationRepositoryProvider.overrideWithValue(mockRepo),
            verificationCacheRepositoryProvider.overrideWithValue(mockCache),
            isOnlineProvider.overrideWithValue(true),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.byKey(const Key('theme_dark_radio')), findsOneWidget);
      await tester.tap(find.byKey(const Key('theme_dark_radio')));
      await tester.pumpAndSettle();
      expect(prefs.getString(AppConstants.keyThemeMode), equals('dark'));
    });

    testWidgets('E2E Step 3: Verification Result and PDF Export Options',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        createTestWidget(
          prefs: prefs,
          authRepo: mockAuth,
          overrides: [
            verificationRepositoryProvider.overrideWithValue(mockRepo),
            verificationCacheRepositoryProvider.overrideWithValue(mockCache),
            isOnlineProvider.overrideWithValue(true),
          ],
          child: MaterialApp(
            home: VerificationResultScreen(
              verificationId: 'ver-e2e-001',
              initialData: sampleDetail,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Thermal Properties of Water'), findsOneWidget);
      expect(find.text('SUPPORTED'), findsWidgets);
      expect(find.byKey(const Key('result_export_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('result_export_button')));
      await tester.pumpAndSettle();

      expect(find.text('Download PDF Report'), findsOneWidget);
      expect(find.text('Export Structured JSON'), findsOneWidget);
      expect(find.text('Export Claims CSV'), findsOneWidget);
    });
  });
}
