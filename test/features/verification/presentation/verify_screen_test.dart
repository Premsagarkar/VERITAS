import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/core/network/connectivity_service.dart';
import 'package:veritas/core/theme/app_theme.dart';
import 'package:veritas/features/verification/presentation/screens/verify_screen.dart';

void main() {
  testWidgets('VerifyScreen validates character length and offline disablement',
      (WidgetTester tester) async {
    // 1. Online state
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isOnlineProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const VerifyScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final inputFinder = find.byKey(const Key('verify_input_field'));
    final submitFinder = find.byKey(const Key('verify_submit_button'));

    expect(inputFinder, findsOneWidget);
    expect(submitFinder, findsOneWidget);

    // Initial state: 0 chars -> submit button disabled
    FilledButton button = tester.widget<FilledButton>(submitFinder);
    expect(button.onPressed, isNull);

    // Enter valid text (> 10 chars)
    await tester.enterText(inputFinder, 'The quick brown fox jumps over the lazy dog.');
    await tester.pump();

    button = tester.widget<FilledButton>(submitFinder);
    expect(button.onPressed, isNotNull);

    // 2. Offline state
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isOnlineProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const VerifyScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Offline banner should be visible
    expect(find.byKey(const Key('offline_banner')), findsOneWidget);
    expect(find.text("You're offline. Previously saved reports remain available."), findsOneWidget);

    // Submit button disabled when offline
    button = tester.widget<FilledButton>(find.byKey(const Key('verify_submit_button')));
    expect(button.onPressed, isNull);
    expect(find.text('Offline - Connect to Verify'), findsOneWidget);
  });
}
