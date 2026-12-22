import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../domain/assistant_models.dart';

/// Talks to the FastAPI Legal Assistant endpoint (`/legal-assistant/chat`).
abstract interface class LegalAssistantRepository {
  Future<AssistantReply> send(List<AssistantTurn> turns);
}

class LegalAssistantRepositoryImpl implements LegalAssistantRepository {
  LegalAssistantRepositoryImpl({required this.api});

  final ApiClient api;

  /// The AI service accepts 1..20 messages, each at most 4000 characters.
  /// Mirror the legacy client and send the most recent 12 turns.
  static const maxTurnsSent = 12;
  static const maxContentLength = 4000;

  @override
  Future<AssistantReply> send(List<AssistantTurn> turns) async {
    final recent = turns.length > maxTurnsSent
        ? turns.sublist(turns.length - maxTurnsSent)
        : turns;
    final payload = [
      for (final turn in recent)
        AssistantTurn(
          role: turn.role,
          content: turn.content.length > maxContentLength
              ? turn.content.substring(0, maxContentLength)
              : turn.content,
        ).toJson(),
    ];
    final data = await api.aiPost(
      ApiEndpoints.legalAssistantChat,
      data: {'messages': payload},
    );
    if (data is! Map) {
      throw const ApiException(
        message:
            'The legal guide returned an unexpected response. '
            'Please try again.',
      );
    }
    try {
      return AssistantReply.fromJson(Map<String, dynamic>.from(data));
    } on FormatException {
      throw const ApiException(
        message:
            'The legal guide returned an unexpected response. '
            'Please try again.',
      );
    }
  }
}

final legalAssistantRepositoryProvider = Provider<LegalAssistantRepository>(
  (ref) => LegalAssistantRepositoryImpl(api: ref.watch(apiClientProvider)),
);
