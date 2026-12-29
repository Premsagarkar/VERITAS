import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/core/errors/exceptions.dart';
import 'package:veritas/core/network/dio_client.dart';

class AssistantCitationItem {
  final String title;
  final String url;
  final String? quote;
  final String? stance;
  final String? sourceType;

  const AssistantCitationItem({
    required this.title,
    required this.url,
    this.quote,
    this.stance,
    this.sourceType,
  });

  factory AssistantCitationItem.fromJson(Map<String, dynamic> json) {
    return AssistantCitationItem(
      title: json['title'] as String? ?? (json['url'] as String? ?? 'Source'),
      url: json['url'] as String? ?? '',
      quote: json['quote'] as String?,
      stance: json['stance'] as String?,
      sourceType: json['sourceType'] as String?,
    );
  }
}

class AssistantChatResult {
  final String conversationId;
  final String intent;
  final String responseFormat;
  final String answer;
  final String? safetyNotice;
  final List<String> followUpQuestions;
  final Map<String, dynamic>? verification;
  final List<AssistantCitationItem> citations;
  final bool requiresClarification;
  final bool isUnsafe;

  const AssistantChatResult({
    required this.conversationId,
    required this.intent,
    required this.responseFormat,
    required this.answer,
    this.safetyNotice,
    this.followUpQuestions = const [],
    this.verification,
    this.citations = const [],
    this.requiresClarification = false,
    this.isUnsafe = false,
  });

  factory AssistantChatResult.fromJson(Map<String, dynamic> json) {
    return AssistantChatResult(
      conversationId: json['conversationId'] as String? ?? '',
      intent: json['intent'] as String? ?? 'GENERAL',
      responseFormat: json['responseFormat'] as String? ?? 'CONVERSATIONAL',
      answer: json['answer'] as String? ?? '',
      safetyNotice: json['safetyNotice'] as String?,
      followUpQuestions: (json['followUpQuestions'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      verification: json['verification'] as Map<String, dynamic>?,
      citations: (json['citations'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AssistantCitationItem.fromJson)
          .toList(),
      requiresClarification: json['requiresClarification'] as bool? ?? false,
      isUnsafe: json['isUnsafe'] as bool? ?? false,
    );
  }
}

abstract class AssistantRepository {
  Future<AssistantChatResult> sendMessage({
    required String message,
    String? conversationId,
    String mode = 'auto',
  });
}

class RemoteAssistantRepository implements AssistantRepository {
  final DioClient _dioClient;

  RemoteAssistantRepository(this._dioClient);

  @override
  Future<AssistantChatResult> sendMessage({
    required String message,
    String? conversationId,
    String mode = 'auto',
  }) async {
    try {
      final response = await _dioClient.dio.post(
        '/api/v1/assistant/chat',
        data: {
          'message': message,
          if (conversationId != null && conversationId.isNotEmpty)
            'conversationId': conversationId,
          'mode': mode,
        },
      );
      return AssistantChatResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final err = e.error;
      if (err is AppException) {
        throw err;
      }
      throw NetworkException(
        e.message ?? 'Failed to reach VERITAS Assistant.',
      );
    }
  }
}

final assistantRepositoryProvider = Provider<AssistantRepository>((ref) {
  return RemoteAssistantRepository(ref.watch(dioClientProvider));
});
