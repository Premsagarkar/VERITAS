import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/core/network/connectivity_service.dart';
import 'package:veritas/features/assistant/data/assistant_repository.dart';
import 'package:veritas/features/assistant/presentation/screens/assistant_screen.dart';

class FakeAssistantRepository implements AssistantRepository {
  @override
  Future<AssistantChatResult> sendMessage({
    required String message,
    String? conversationId,
    String mode = 'auto',
  }) async {
    return AssistantChatResult(
      conversationId: conversationId ?? 'conv-test-1',
      intent: 'DIET_NUTRITION',
      responseFormat: 'DIET_PLAN',
      answer: '## Gym Diet Plan\n| Meal | Protein |\n| --- | --- |\n| Breakfast | 30g |\n```python\nprint("hello")\n```',
      safetyNotice: 'Health & Nutrition Notice: General educational purposes only.',
      followUpQuestions: ['I am vegetarian', 'Explain simpler'],
      citations: const [
        AssistantCitationItem(
          title: 'Protein Synthesis Review',
          url: 'https://example.org/protein',
          quote: 'Dietary protein supports muscle protein synthesis.',
        ),
      ],
    );
  }
}

void main() {
  testWidgets('AssistantScreen renders adaptive markdown, tables, code, safety notice, and follow-ups', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          assistantRepositoryProvider.overrideWithValue(FakeAssistantRepository()),
          isOnlineProvider.overrideWith((ref) => true),
        ],
        child: const MaterialApp(home: AssistantScreen()),
      ),
    );

    await tester.enterText(find.byKey(const Key('assistant_input_field')), 'I need a diet plan for gym workout');
    await tester.tap(find.byKey(const Key('assistant_send_button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('DIET_NUTRITION • DIET_PLAN'), findsOneWidget);
    expect(find.textContaining('Health & Nutrition Notice'), findsOneWidget);
    expect(find.text('Gym Diet Plan'), findsOneWidget);
    expect(find.text('Breakfast'), findsOneWidget);
    expect(find.text('Protein Synthesis Review'), findsOneWidget);
    expect(find.text('I am vegetarian'), findsOneWidget);
  });
}
