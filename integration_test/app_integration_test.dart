import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/features/auth/domain/models/auth_state.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/features/verification/presentation/screens/verification_result_screen.dart';
import 'package:veritas/features/history/presentation/screens/history_screen.dart';
import 'package:veritas/features/settings/presentation/screens/settings_screen.dart';

import '../test/helpers/test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('VERITAS End-to-End User Flow Integration Tests', () {
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyOnboardingCompleted: true,
      });
      prefs = await SharedPreferences.getInstance();
    });

    testWidgets('Complete End-to-End Verification, History, PDF & Settings Flow',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final mockAuth = MockAuthRepository(
        initialUser: const AuthUser(
          id: 'e2e-user-001',
          email: 'researcher@veritas.ai',
          displayName: 'Dr. Veritas',
          isEmailVerified: true,
          isAdmin: false,
        ),
      );

      // 1. Launch Main Application
      await tester.pumpWidget(
        createTestWidget(
          prefs: prefs,
          authRepo: mockAuth,
        ),
      );
      await tester.pumpAndSettle();

      // Verify dashboard loaded with greeting
      expect(find.byKey(const Key('dashboard_greeting_text')), findsOneWidget);
      expect(find.textContaining('Dr. Veritas'), findsOneWidget);

      // 2. Navigate to History Screen
      await tester.tap(find.byKey(const Key('dashboard_history_button')));
      await tester.pumpAndSettle();
      expect(find.byType(HistoryScreen), findsOneWidget);

      // 3. Navigate to Settings Screen & Switch Theme Mode
      await tester.pumpWidget(
        createTestWidget(
          prefs: prefs,
          authRepo: mockAuth,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.byKey(const Key('theme_dark_radio')), findsOneWidget);
      await tester.tap(find.byKey(const Key('theme_dark_radio')));
      await tester.pumpAndSettle();
      expect(prefs.getString(AppConstants.keyThemeMode), equals('dark'));

      // 4. Verification Result Screen with PDF Export Flow
      final sampleDetail = VerificationDetail.fromJson({
        'id': 'ver-e2e-001',
        'text': 'Water boils at 100 degrees Celsius and freezes at 0 degrees under standard pressure.',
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

      await tester.pumpWidget(
        createTestWidget(
          prefs: prefs,
          authRepo: mockAuth,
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

      // Tap Export Menu
      await tester.tap(find.byKey(const Key('result_export_button')));
      await tester.pumpAndSettle();
      expect(find.text('Download PDF Report'), findsOneWidget);
      expect(find.text('Export Structured JSON'), findsOneWidget);
      expect(find.text('Export Claims CSV'), findsOneWidget);
    });
  });
}
