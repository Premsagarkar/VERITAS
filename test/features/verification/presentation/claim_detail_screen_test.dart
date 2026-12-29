import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/core/theme/app_theme.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/features/verification/presentation/screens/claim_detail_screen.dart';

void main() {
  const testClaim = ClaimModel(
    id: 'CLM-001',
    verificationId: 'v-test-123',
    originalClaim: 'The sky appears blue due to Rayleigh scattering.',
    resolvedClaim: 'The sky appears blue due to Rayleigh scattering of sunlight by atmospheric molecules.',
    verdict: 'SUPPORTED',
    confidenceScore: 0.94,
    explanation: 'Corroborated by atmospheric physics publications explaining preferential scattering of shorter wavelengths.',
    temporal: TemporalInfo(
      claimTimeframe: 'present',
      isCurrentClaim: true,
      outdatedFlag: true,
      explanation: 'Note on historic terminology vs modern dispersion model.',
    ),
    supportingPassages: [
      EvidencePassage(
        sourceName: 'NASA Earth Observatory',
        title: 'Atmospheric Optics & Scattering',
        url: 'https://earthobservatory.nasa.gov/features/BlueSky',
        publishedDate: '2024-05-10',
        quote: 'Rayleigh scattering causes the shorter blue wavelengths of light to scatter across the sky.',
        explanation: 'Direct physical mechanism match.',
        sourceType: 'Government / Public Science',
        authorityScore: 0.95,
        qualityScore: 0.96,
      ),
    ],
    contradictingPassages: [
      EvidencePassage(
        sourceName: 'Historic Misconceptions Archive',
        title: 'Ocean Reflection Theory (Refuted)',
        url: 'https://example.org/historic-theories',
        publishedDate: '2020-01-01',
        quote: 'Older belief that the sky is blue solely because it reflects the ocean is incorrect.',
        explanation: 'Historical misconception contrast.',
        sourceType: 'Academic Archive',
        authorityScore: 0.85,
        qualityScore: 0.88,
      ),
    ],
  );

  Widget createWidgetUnderTest(ClaimModel claim) {
    return ProviderScope(
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: ClaimDetailScreen(claim: claim),
      ),
    );
  }

  testWidgets('ClaimDetailScreen renders claim, verdict badge, explanation, temporal note, and passages',
      (WidgetTester tester) async {
    await tester.pumpWidget(createWidgetUnderTest(testClaim));
    await tester.pumpAndSettle();

    // Verify claim text & verdict badge
    expect(find.byKey(const Key('claim_verdict_badge')), findsOneWidget);
    expect(find.text('SUPPORTED'), findsAtLeastNWidgets(1));
    expect(find.byKey(const Key('claim_confidence_score')), findsOneWidget);
    expect(find.text('94% Confidence'), findsOneWidget);
    expect(find.byKey(const Key('claim_resolved_text')), findsOneWidget);

    // Verify Explanation
    expect(find.byKey(const Key('claim_explanation_text')), findsOneWidget);
    expect(find.text('WHY THIS VERDICT?'), findsOneWidget);

    // Verify Temporal card
    expect(find.byKey(const Key('claim_temporal_card')), findsOneWidget);
    expect(find.text('Temporal Status: Outdated / Past Assertion'), findsOneWidget);

    // Verify Supporting & Contradicting passages
    expect(find.text('SUPPORTING EVIDENCE (1)'), findsOneWidget);
    expect(find.text('NASA Earth Observatory'), findsOneWidget);
    expect(find.text('Atmospheric Optics & Scattering'), findsOneWidget);

    // Scroll to see contradicting evidence
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();

    expect(find.text('CONTRADICTING EVIDENCE (1)'), findsOneWidget);
    expect(find.text('Historic Misconceptions Archive'), findsOneWidget);

    // Verify Open source button
    expect(find.byKey(Key('open_source_button_${"https://earthobservatory.nasa.gov/features/BlueSky".hashCode}')), findsWidgets);
  });
}
