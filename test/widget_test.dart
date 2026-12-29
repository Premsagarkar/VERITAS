import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/features/onboarding/presentation/screens/onboarding_screen.dart';

import 'helpers/test_helpers.dart';

void main() {
  testWidgets('App smoke test launches Onboarding for new users', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      AppConstants.keyOnboardingCompleted: false,
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(createTestWidget(
      prefs: prefs,
      authRepo: MockAuthRepository(),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text(AppConstants.appName), findsNothing); // Inside onboarding it shows specific steps
  });
}
