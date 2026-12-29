import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/core/theme/app_theme.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/features/verification/presentation/screens/verification_result_screen.dart';

void main() {
  const testVerification = VerificationDetail(
    id: 'v-test-123',
    ownerId: 'user-123',
    text: 'Water boils at 100 degrees Celsius at sea level. The telescope was launched in December 2021.',
    title: 'Thermodynamics & Space Analysis',
    status: 'COMPLETED',
    verdict: 'SUPPORTED',
    confidenceScore: 0.92,
    claimCount: 2,
    supportedCount: 2,
    contradictedCount: 0,
    unsupportedCount: 0,
    evidenceCoverage: 100.0,
    explanation: 'Corroborated by NIST thermodynamics tables and NASA flight manifests.',
    conflict: true,
    conflictCount: 1,
    saved: false,
    claims: [
      ClaimModel(
        id: 'CLM-001',
        verificationId: 'v-test-123',
        originalClaim: 'Water boils at 100 degrees Celsius at sea level.',
        resolvedClaim: 'Water boils at 100 degrees Celsius at standard atmospheric pressure.',
        verdict: 'SUPPORTED',
        confidenceScore: 0.95,
        supportingSourcesCount: 1,
        contradictingSourcesCount: 0,
        explanation: 'Confirmed by NIST chemistry standards.',
      ),
      ClaimModel(
        id: 'CLM-002',
        verificationId: 'v-test-123',
        originalClaim: 'The telescope was launched in December 2021.',
        resolvedClaim: 'The James Webb Space Telescope was launched in December 2021.',
        verdict: 'SUPPORTED',
        confidenceScore: 0.89,
        supportingSourcesCount: 1,
        contradictingSourcesCount: 0,
        explanation: 'Confirmed by NASA official launch records.',
      ),
    ],
  );

  Widget createWidgetUnderTest(VerificationDetail data) {
    return ProviderScope(
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: VerificationResultScreen(
          verificationId: data.id,
          initialData: data,
        ),
      ),
    );
  }

  testWidgets('VerificationResultScreen renders verdict, coverage, conflict banner, and claims',
      (WidgetTester tester) async {
    await tester.pumpWidget(createWidgetUnderTest(testVerification));
    await tester.pumpAndSettle();

    // Verify overall verdict
    expect(find.byKey(const Key('result_overall_verdict')), findsOneWidget);
    expect(find.text('SUPPORTED'), findsAtLeastNWidgets(1));
    expect(find.text('92% Confidence'), findsOneWidget);

    // Verify Conflict Banner
    expect(find.byKey(const Key('result_conflict_banner')), findsOneWidget);
    expect(find.text('Evidence Conflict Detected'), findsOneWidget);

    // Verify Metrics
    expect(find.text('100%'), findsOneWidget); // Coverage
    expect(find.text('Claims Corroborated'), findsOneWidget);

    // Verify Claims Cards
    expect(find.byKey(const Key('claim_card_CLM-001')), findsOneWidget);
    expect(find.text('Water boils at 100 degrees Celsius at standard atmospheric pressure.'), findsOneWidget);
    expect(find.text('Confirmed by NIST chemistry standards.'), findsOneWidget);

    // Scroll down to check subsequent claims
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('claim_card_CLM-002')), findsOneWidget);
    expect(find.text('The James Webb Space Telescope was launched in December 2021.'), findsOneWidget);

    // Verify Bookmark & Export icons
    expect(find.byKey(const Key('result_export_button')), findsOneWidget);
    expect(find.byKey(const Key('result_save_button')), findsOneWidget);
  });

  testWidgets(
      'VerificationResultScreen fetches full claims when initialData is summary-only with empty claims',
      (WidgetTester tester) async {
    const summaryOnly = VerificationDetail(
      id: 'v-summary-123',
      ownerId: 'user-123',
      text: 'Mumbai is the capital of India. An adult human has 206 bones.',
      title: 'Mumbai & Bones',
      status: 'COMPLETED',
      verdict: 'UNSUPPORTED',
      confidenceScore: 0.78,
      claimCount: 2,
      supportedCount: 1,
      contradictedCount: 1,
      unsupportedCount: 0,
      evidenceCoverage: 100.0,
      claims: [],
    );

    const fullDetail = VerificationDetail(
      id: 'v-summary-123',
      ownerId: 'user-123',
      text: 'Mumbai is the capital of India. An adult human has 206 bones.',
      title: 'Mumbai & Bones',
      status: 'COMPLETED',
      verdict: 'UNSUPPORTED',
      confidenceScore: 0.78,
      claimCount: 2,
      supportedCount: 1,
      contradictedCount: 1,
      unsupportedCount: 0,
      evidenceCoverage: 100.0,
      claims: [
        ClaimModel(
          id: 'CLM-001',
          verificationId: 'v-summary-123',
          originalClaim: 'Mumbai is the capital of India.',
          resolvedClaim: 'Mumbai is the capital of India.',
          verdict: 'CONTRADICTED',
          confidenceScore: 0.80,
          explanation: 'New Delhi is the capital of India.',
        ),
        ClaimModel(
          id: 'CLM-002',
          verificationId: 'v-summary-123',
          originalClaim: 'An adult human has 206 bones.',
          resolvedClaim: 'An adult human has 206 bones.',
          verdict: 'SUPPORTED',
          confidenceScore: 0.82,
          explanation: 'Confirmed by anatomy references.',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          verificationDetailProvider('v-summary-123').overrideWith((ref) async => fullDetail),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const VerificationResultScreen(
            verificationId: 'v-summary-123',
            initialData: summaryOnly,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 claims'), findsOneWidget);
    expect(find.text('0 claims'), findsNothing);
    expect(find.byKey(const Key('claim_card_CLM-001')), findsOneWidget);
    expect(find.text('Mumbai is the capital of India.'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('claim_card_CLM-002')), findsOneWidget);
    expect(find.text('An adult human has 206 bones.'), findsOneWidget);
  });

  testWidgets(
      'VerificationResultScreen shows clear message when no checkable claims are found',
      (WidgetTester tester) async {
    const emptyClaimsResult = VerificationDetail(
      id: 'v-empty-123',
      ownerId: 'user-123',
      text: 'Pacific Ocean and Vitamin C',
      title: 'Pacific Ocean and Vitamin C',
      status: 'COMPLETED',
      verdict: 'UNSUPPORTED',
      confidenceScore: 0.0,
      claimCount: 0,
      supportedCount: 0,
      contradictedCount: 0,
      unsupportedCount: 0,
      evidenceCoverage: 0.0,
      explanation: 'No checkable factual claim found. Enter full sentences.',
      claims: [],
    );

    await tester.pumpWidget(createWidgetUnderTest(emptyClaimsResult));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('no_claims_message')), findsOneWidget);
    expect(
      find.text('No checkable factual claim found. Enter full sentences.'),
      findsOneWidget,
    );
  });
}
