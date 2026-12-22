import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../domain/assistant_models.dart';

/// Account-owned Legal Assistant conversations stored by the Spring backend
/// in `saved_ai_chat` (`/api/ai-chats`). Client accounts only.
abstract interface class SavedAiChatRepository {
  Future<List<AssistantChatSummary>> listChats();
  Future<List<AssistantMessage>> loadChat(String chatId);
  Future<String> saveChat(String? chatId, List<AssistantMessage> messages);
  Future<void> deleteChat(String chatId);
}

class SavedAiChatRepositoryImpl implements SavedAiChatRepository {
  SavedAiChatRepositoryImpl({required this.api});

  final ApiClient api;

  @override
  Future<List<AssistantChatSummary>> listChats() async {
    final data = await api.get(ApiEndpoints.aiChats);
    if (data is! Map) return const [];
    final raw = data['items'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map(
          (item) =>
              AssistantChatSummary.fromJson(Map<String, dynamic>.from(item)),
        )
        .where((item) => item.id.isNotEmpty)
        .toList();
  }

  @override
  Future<List<AssistantMessage>> loadChat(String chatId) async {
    final data = await api.get(ApiEndpoints.aiChat(chatId));
    if (data is! Map) {
      throw const ApiException(
        message: 'Could not load this chat. Please try again.',
      );
    }
    final raw = data['messages'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map(
          (item) => AssistantMessage.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  @override
  Future<String> saveChat(
    String? chatId,
    List<AssistantMessage> messages,
  ) async {
    final payload = {
      'messages': messages.map((message) => message.toJson()).toList(),
    };
    final dynamic data;
    if (chatId == null || chatId.isEmpty) {
      data = await api.post(ApiEndpoints.aiChats, data: payload);
    } else {
      data = await api.put(ApiEndpoints.aiChat(chatId), data: payload);
    }
    if (data is! Map) {
      throw const ApiException(
        message: 'Could not save your chat. Please retry.',
      );
    }
    final id = (data['id'] ?? '').toString().trim();
    if (id.isEmpty) {
      throw const ApiException(
        message: 'Could not save your chat. Please retry.',
      );
    }
    return id;
  }

  @override
  Future<void> deleteChat(String chatId) async {
    await api.delete(ApiEndpoints.aiChat(chatId));
  }
}

final savedAiChatRepositoryProvider = Provider<SavedAiChatRepository>(
  (ref) => SavedAiChatRepositoryImpl(api: ref.watch(apiClientProvider)),
);

final savedAiChatsProvider = FutureProvider<List<AssistantChatSummary>>(
  (ref) => ref.watch(savedAiChatRepositoryProvider).listChats(),
  // The history screen shows an explicit retry action.
  retry: (_, _) => null,
);
