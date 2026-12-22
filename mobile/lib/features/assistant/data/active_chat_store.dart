import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which Legal Assistant chat was last open for each account so
/// reopening the assistant resumes it (mirrors the legacy per-user
/// `active_legal_guide_chat` preference).
abstract interface class ActiveAssistantChatStore {
  Future<String?> read(String userId);
  Future<void> write(String userId, String? chatId);
}

class SharedPreferencesActiveAssistantChatStore
    implements ActiveAssistantChatStore {
  const SharedPreferencesActiveAssistantChatStore();

  static String _key(String userId) => 'active_legal_guide_chat_$userId';

  @override
  Future<String?> read(String userId) async {
    if (userId.trim().isEmpty) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(_key(userId))?.trim();
      return value == null || value.isEmpty ? null : value;
    } catch (_) {
      // Preference storage is best-effort; the chat still works without it.
      return null;
    }
  }

  @override
  Future<void> write(String userId, String? chatId) async {
    if (userId.trim().isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (chatId == null || chatId.trim().isEmpty) {
        await prefs.remove(_key(userId));
      } else {
        await prefs.setString(_key(userId), chatId.trim());
      }
    } catch (_) {
      // Best-effort: failing to remember the active chat must not break chat.
    }
  }
}

/// Simple in-memory store used by tests.
class InMemoryActiveAssistantChatStore implements ActiveAssistantChatStore {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String userId) async => _values[userId];

  @override
  Future<void> write(String userId, String? chatId) async {
    if (chatId == null || chatId.isEmpty) {
      _values.remove(userId);
    } else {
      _values[userId] = chatId;
    }
  }
}

final activeAssistantChatStoreProvider = Provider<ActiveAssistantChatStore>(
  (ref) => const SharedPreferencesActiveAssistantChatStore(),
);
