import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/core/theme/app_theme.dart';
import 'package:veritas/features/verification/data/verification_repository.dart';
import 'package:veritas/features/verification/domain/models/verification_models.dart';
import 'package:veritas/features/verification/presentation/screens/progress_screen.dart';

void main() {
  testWidgets('ProgressScreen displays live stage message, percentage',
      (WidgetTester tester) async {
    const runningProgress = JobProgress(
      jobId: 'job-123',
      verificationId: 'v-123',
      status: 'PROCESSING',
      stage: 'SEARCHING_EVIDENCE',
      stageMessage: 'Searching evidence providers...',
      progress: 50.0,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          jobProgressStreamProvider('job-123').overrideWith(
            (ref) => Stream.value(runningProgress),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ProgressScreen(jobId: 'job-123', initialVerificationId: 'v-123'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('progress_percentage_text')), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.byKey(const Key('progress_stage_message')), findsOneWidget);
    expect(find.text('Searching evidence providers...'), findsOneWidget);
    expect(find.text('SEARCHING_EVIDENCE'), findsOneWidget);
  });

  testWidgets('ProgressScreen handles FAILED state with retry button',
      (WidgetTester tester) async {
    const failedProgress = JobProgress(
      jobId: 'job-failed',
      verificationId: 'v-failed',
      status: 'FAILED',
      stage: 'FAILED',
      errorMessage: 'Evidence retrieval timeout occurred after 3 attempts.',
      progress: 100.0,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          jobProgressStreamProvider('job-failed').overrideWith(
            (ref) => Stream.value(failedProgress),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ProgressScreen(jobId: 'job-failed', initialVerificationId: 'v-failed'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Verification Failed'), findsOneWidget);
    expect(find.text('Evidence retrieval timeout occurred after 3 attempts.'), findsOneWidget);
    expect(find.byKey(const Key('progress_retry_button')), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
