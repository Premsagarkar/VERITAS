import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/features/admin/data/admin_repository.dart';
import 'package:veritas/features/admin/domain/models/admin_metrics.dart';
import 'package:veritas/features/admin/presentation/providers/admin_provider.dart';
import 'package:veritas/features/admin/presentation/screens/admin_screen.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/dashboard/presentation/screens/dashboard_screen.dart';

import '../../../helpers/test_helpers.dart';

class MockAdminRepository implements BaseAdminRepository {
  bool shouldThrow = false;
  AdminMetrics metrics = const AdminMetrics(
    usersCount: 142,
    totalJobs: 520,
    jobsByStatus: {
      'COMPLETED': 480,
      'PROCESSING': 12,
      'RETRIEVING_EVIDENCE': 8,
      'ANALYZING': 6,
      'QUEUED': 4,
      'FAILED': 10,
    },
    claimsProcessed: 1840,
    systemErrors: 12,
    averageProcessingTimeMs: 1420.0,
    stageDurationsMs: {
      'INPUT_PROCESSING': 50.0,
      'CLAIM_EXTRACTION': 450.0,
      'ENTITY_RESOLUTION': 300.0,
      'EVIDENCE_RETRIEVAL': 800.0,
      'STANCE_COMPARISON': 600.0,
      'VERDICT_SYNTHESIS': 120.0,
    },
    apiUsagePerProvider: {
      'anthropic': {
        'calls': 890,
        'tokens': 1250000,
        'costUsd': 18.75,
        'avgLatencyMs': 950.0,
      },
      'wikipedia': {
        'calls': 410,
        'tokens': 0,
        'costUsd': 0.0,
        'avgLatencyMs': 280.0,
      },
      'openalex': {
        'calls': 320,
        'tokens': 0,
        'costUsd': 0.0,
        'avgLatencyMs': 410.0,
      },
    },
    storageUsage: {
      'totalJobsStored': 520,
      'totalAuditLogs': 1890,
      'totalUsageEvents': 3420,
      'estimatedDatabaseRecords': 5830,
    },
    failedJobs: [
      FailedJobSummary(
        jobId: 'job-err-101',
        verificationId: 'ver-err-101',
        errorCategory: 'TIMEOUT_ERROR',
        errorMessage: 'Wikipedia API timeout after 5000ms',
        createdAt: '2026-10-08T12:00:00Z',
        durationMs: 5000,
      ),
      FailedJobSummary(
        jobId: 'job-err-102',
        verificationId: 'ver-err-102',
        errorCategory: 'RATE_LIMIT_ERROR',
        errorMessage: 'Provider rate limit exceeded (429)',
        createdAt: '2026-10-08T12:30:00Z',
        durationMs: 1200,
      ),
    ],
  );

  @override
  Future<AdminMetrics> getMetrics() async {
    if (shouldThrow) throw Exception('Failed to connect to backend server');
    return metrics;
  }

  @override
  Future<List<FailedJobSummary>> getFailedJobs() async {
    if (shouldThrow) throw Exception('Failed to load failed jobs');
    return metrics.failedJobs;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AdminScreen & Access Control Widget Tests', () {
    late SharedPreferences prefs;
    late MockAdminRepository mockAdminRepo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      mockAdminRepo = MockAdminRepository();
    });

    testWidgets('Non-admin user sees Access Denied view', (tester) async {
      final nonAdminAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'user-standard',
          email: 'standard@veritas.ai',
          isEmailVerified: true,
          isAdmin: false,
        ),
      );

      await tester.pumpWidget(
        createTestWidget(
          prefs: prefs,
          authRepo: nonAdminAuth,
          overrides: [
            adminRepositoryProvider.overrideWithValue(mockAdminRepo),
          ],
          child: const MaterialApp(home: AdminScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Access Denied'), findsOneWidget);
      expect(
        find.textContaining('restricted to system administrators'),
        findsOneWidget,
      );
      expect(find.text('System Overview'), findsNothing);
    });

    testWidgets('Admin user sees complete operational metrics & charts',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final adminAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'user-admin',
          email: 'admin@veritas.ai',
          isEmailVerified: true,
          isAdmin: true,
        ),
      );

      await tester.pumpWidget(
        createTestWidget(
          prefs: prefs,
          authRepo: adminAuth,
          overrides: [
            adminRepositoryProvider.overrideWithValue(mockAdminRepo),
          ],
          child: const MaterialApp(home: AdminScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Verify header & privacy shield
      expect(find.text('Admin Operations & Metrics'), findsOneWidget);
      expect(find.textContaining('Privacy Shield Active'), findsOneWidget);

      // Verify KPI values from mock data
      expect(find.text('Registered Users'), findsOneWidget);
      expect(find.text('142'), findsOneWidget);
      expect(find.text('Total Verification Jobs'), findsOneWidget);
      expect(find.text('520'), findsOneWidget);
      expect(find.text('Claims Processed'), findsOneWidget);
      expect(find.text('1840'), findsOneWidget);
      expect(find.text('System Errors'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);

      // Verify Job Status breakdown
      expect(find.text('Jobs by Operational Status'), findsOneWidget);
      expect(find.textContaining('COMPLETED'), findsOneWidget);
      expect(find.textContaining('FAILED'), findsOneWidget);

      // Verify Provider Breakdown
      expect(find.text('API Usage per Provider'), findsOneWidget);
      expect(find.text('ANTHROPIC'), findsOneWidget);
      expect(find.text('WIKIPEDIA'), findsOneWidget);
      expect(find.text('OPENALEX'), findsOneWidget);

      // Verify Failed Jobs operational log (Sanitized)
      expect(find.text('Failed Jobs (Sanitized)'), findsOneWidget);
      expect(find.text('TIMEOUT_ERROR'), findsOneWidget);
      expect(find.text('RATE_LIMIT_ERROR'), findsOneWidget);
      expect(find.text('Job ID: job-err-101'), findsOneWidget);
    });

    testWidgets('Admin actions appear on Dashboard only when isAdmin=true',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final adminAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'admin-1',
          email: 'admin@veritas.ai',
          isEmailVerified: true,
          isAdmin: true,
        ),
      );

      await tester.pumpWidget(
        createTestWidget(
          prefs: prefs,
          authRepo: adminAuth,
          overrides: [
            adminRepositoryProvider.overrideWithValue(mockAdminRepo),
          ],
          child: const MaterialApp(home: DashboardScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Admin button in AppBar and Action card should both be present
      expect(find.byKey(const Key('dashboard_admin_button')), findsOneWidget);
      expect(find.byKey(const Key('action_admin_console')), findsOneWidget);
      expect(find.text('Admin Operations Console'), findsOneWidget);

      // Re-render with standard user
      final standardAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'standard-1',
          email: 'user@veritas.ai',
          isEmailVerified: true,
          isAdmin: false,
        ),
      );

      await tester.pumpWidget(
        createTestWidget(
          prefs: prefs,
          authRepo: standardAuth,
          overrides: [
            adminRepositoryProvider.overrideWithValue(mockAdminRepo),
          ],
          child: const MaterialApp(home: DashboardScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Admin options must be hidden for standard users
      expect(find.byKey(const Key('dashboard_admin_button')), findsNothing);
      expect(find.byKey(const Key('action_admin_console')), findsNothing);
      expect(find.text('Admin Operations Console'), findsNothing);
    });
  });
}
