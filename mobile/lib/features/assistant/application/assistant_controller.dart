import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/date_format.dart';
import '../../lawyers/data/lawyer_discovery_repository.dart';
import '../../lawyers/domain/lawyer_models.dart';
import '../data/active_chat_store.dart';
import '../data/legal_assistant_repository.dart';
import '../data/saved_ai_chat_repository.dart';
import '../domain/assistant_models.dart';
import '../domain/assistant_reply_policy.dart';

const Object _unset = Object();

@immutable
class AssistantState {
  const AssistantState({
    required this.messages,
    this.loading = false,
    this.openingChat = false,
    this.error,
    this.chatId,
  });

  final List<AssistantMessage> messages;

  /// Waiting for a reply / saving (composer and new-chat are blocked).
  final bool loading;

  /// Loading a stored conversation from the backend.
  final bool openingChat;

  final String? error;
  final String? chatId;

  bool get isBusy => loading || openingChat;

  AssistantState copyWith({
    List<AssistantMessage>? messages,
    bool? loading,
    bool? openingChat,
    Object? error = _unset,
    Object? chatId = _unset,
  }) {
    return AssistantState(
      messages: messages ?? this.messages,
      loading: loading ?? this.loading,
      openingChat: openingChat ?? this.openingChat,
      error: identical(error, _unset) ? this.error : error as String?,
      chatId: identical(chatId, _unset) ? this.chatId : chatId as String?,
    );
  }
}

/// Screen-scoped Legal Assistant chat controller.
///
/// Handles AI replies, inline lawyer matching, account-owned saved chats and
/// restoring the active chat. Mirrors the legacy `LegalAssistantViewModel`.
class AssistantController extends ChangeNotifier {
  AssistantController({
    required this.assistantRepository,
    required this.discoveryRepository,
    required this.savedChats,
    required this.activeChatStore,
    required this.userId,
    this.onChatsChanged,
  }) : _state = AssistantState(messages: [assistantWelcomeMessage()]);

  static const minMessageLength = 3;
  static const maxMessageLength = 4000;
  static const minMatchingQueryLength = 8;

  final LegalAssistantRepository assistantRepository;
  final LawyerDiscoveryRepository discoveryRepository;
  final SavedAiChatRepository savedChats;
  final ActiveAssistantChatStore activeChatStore;
  final String userId;
  final VoidCallback? onChatsChanged;

  AssistantState _state;
  bool _disposed = false;
  bool _replyPending = false;
  String? _pendingRestoreId;
  int _sequence = 0;
  int _epoch = 0;
  final _AsyncMutex _saveMutex = _AsyncMutex();

  AssistantState get state => _state;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit(AssistantState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  AssistantMessage? _messageById(String id) {
    for (final message in _state.messages) {
      if (message.id == id) return message;
    }
    return null;
  }

  void _replaceMessage(
    String id,
    AssistantMessage Function(AssistantMessage message) update,
  ) {
    var found = false;
    final next = [
      for (final message in _state.messages)
        if (message.id == id)
          () {
            found = true;
            return update(message);
          }()
        else
          message,
    ];
    if (!found) return;
    _emit(_state.copyWith(messages: next));
  }

  String _newId(bool sent) =>
      '${DateTime.now().microsecondsSinceEpoch}-${sent ? 'user' : 'assistant'}-${_sequence++}';

  List<AssistantTurn> _turns() => [
    for (final message in _state.messages)
      if (!message.isWelcome && message.text.trim().isNotEmpty)
        AssistantTurn(
          role: message.isUser ? 'user' : 'assistant',
          content: message.text,
        ),
  ];

  Future<void> _writeActive(String? chatId) async {
    try {
      await activeChatStore.write(userId, chatId);
    } catch (_) {
      // Remembering the active chat is best-effort.
    }
  }

  /// Resumes the account's last active chat when the screen opens, or resets
  /// if that chat was cleared/deleted elsewhere (for example in history).
  Future<void> resumeActiveChat() async {
    if (_disposed) return;
    String? stored;
    try {
      stored = await activeChatStore.read(userId);
    } catch (_) {
      stored = null;
    }
    if (_disposed) return;
    final activeId = stored?.trim() ?? '';
    if (activeId.isEmpty) {
      if (_state.chatId != null && !_state.loading && !_state.openingChat) {
        _resetChat();
      }
      return;
    }
    if (activeId == _state.chatId || _state.loading || _state.openingChat) {
      return;
    }
    await openChat(activeId);
  }

  /// Loads a stored conversation from `/api/ai-chats/{id}`.
  Future<void> openChat(String rawId) async {
    final id = rawId.trim();
    if (id.isEmpty ||
        id == _state.chatId ||
        _state.loading ||
        _state.openingChat) {
      return;
    }
    _pendingRestoreId = id;
    _epoch++;
    final previousChatId = _state.chatId;
    _emit(
      AssistantState(
        messages: [assistantWelcomeMessage()],
        openingChat: true,
        chatId: previousChatId,
      ),
    );
    try {
      final saved = await savedChats.loadChat(id);
      if (_disposed) return;
      _pendingRestoreId = null;
      _replyPending = saved.isNotEmpty && saved.last.isUser;
      final messages = saved.isEmpty ? [assistantWelcomeMessage()] : saved;
      _emit(
        AssistantState(
          messages: messages,
          chatId: id,
          error: _replyPending
              ? 'The last message has no reply yet. Tap Retry.'
              : null,
        ),
      );
      unawaited(_writeActive(id));
    } catch (error) {
      if (_disposed) return;
      final message = error is ApiException && error.message.trim().isNotEmpty
          ? error.message.trim()
          : 'Could not load this chat. Please try again.';
      _emit(
        AssistantState(
          messages: [assistantWelcomeMessage()],
          chatId: previousChatId,
          error: message,
        ),
      );
    }
  }

  void _resetChat() {
    _epoch++;
    _pendingRestoreId = null;
    _replyPending = false;
    _emit(AssistantState(messages: [assistantWelcomeMessage()]));
    unawaited(_writeActive(null));
  }

  void newChat() {
    if (_state.loading || _state.openingChat) return;
    _resetChat();
  }

  /// Sends a user message and waits for the Legal Assistant reply.
  Future<void> send(String rawText) async {
    if (_disposed ||
        _state.loading ||
        _state.openingChat ||
        _state.error != null) {
      return;
    }
    final content = rawText.trim();
    if (content.length < minMessageLength ||
        content.length > maxMessageLength) {
      return;
    }
    final userMessage = AssistantMessage(
      id: _newId(true),
      text: content,
      timestamp: formatClockTime(DateTime.now()),
      isUser: true,
    );
    _replyPending = true;
    _emit(
      _state.copyWith(
        messages: [..._state.messages, userMessage],
        loading: true,
        error: null,
      ),
    );
    await _loadReply();
  }

  Future<void> _loadReply() async {
    try {
      // Persist the user's message before calling the provider, matching the
      // legacy flow so a timeout leaves the conversation available.
      await _persistCurrent();
      if (_disposed) return;

      final turns = _turns();
      final response = await assistantRepository.send(turns);
      if (_disposed) return;

      final display = AssistantReplyPolicy.composeDisplayReply(response);
      final userTurns = turns
          .where((turn) => turn.role == 'user')
          .map((turn) => turn.content)
          .toList();
      final latestUser = userTurns.isEmpty ? '' : userTurns.last;
      final userContext = userTurns.join('\n');
      final recommendationQuery = AssistantReplyPolicy.matchingQuery(
        status: response.status,
        requested: response.lawyerMatchingRequested,
        query: response.recommendationQuery,
        summary: response.caseSummary,
        reply: display,
        latestUserMessage: latestUser,
        userContext: userContext,
      );

      final reply = AssistantMessage(
        id: _newId(false),
        text: display,
        timestamp: formatClockTime(DateTime.now()),
        isUser: false,
        recommendationQuery: recommendationQuery,
      );
      _replyPending = false;
      _emit(
        _state.copyWith(
          messages: [..._state.messages, reply],
          loading: false,
          error: null,
        ),
      );
      await _persistCurrent();
    } catch (error) {
      if (_disposed) return;
      _emit(
        _state.copyWith(loading: false, error: _assistantErrorMessage(error)),
      );
    }
  }

  /// Retries the last failed operation: opening a chat, requesting a reply or
  /// saving the conversation.
  Future<void> retry() async {
    if (_disposed ||
        _state.loading ||
        _state.openingChat ||
        _state.error == null) {
      return;
    }
    final restoreId = _pendingRestoreId;
    if (restoreId != null) {
      await openChat(restoreId);
      return;
    }
    _emit(_state.copyWith(loading: true, error: null));
    if (_replyPending) {
      await _loadReply();
      return;
    }
    try {
      await _persistCurrent();
      if (_disposed) return;
      _emit(_state.copyWith(loading: false, error: null));
    } catch (error) {
      if (_disposed) return;
      _emit(
        _state.copyWith(loading: false, error: _assistantErrorMessage(error)),
      );
    }
  }

  /// Runs inline lawyer matching for an assistant message, optionally with a
  /// clarification answer appended to the original case query.
  Future<void> findLawyers(
    String messageId, {
    String? clarificationAnswer,
  }) async {
    if (_disposed || _state.error != null) return;
    final message = _messageById(messageId);
    if (message == null) return;
    final query = message.matchingQueryFor(clarificationAnswer);
    if (query == null) return;
    if (query.trim().length < minMatchingQueryLength) {
      _replaceMessage(
        messageId,
        (item) => item.copyWith(
          matchingError:
              'Please describe the legal issue in a little more detail.',
        ),
      );
      return;
    }

    _replaceMessage(
      messageId,
      (item) => item.copyWith(
        isMatching: true,
        recommendationQuery: query,
        matchingError: null,
      ),
    );

    final AssistantMatchResult result;
    try {
      final match = await discoveryRepository.match(
        query,
        recordInSearchHistory: false,
      );
      switch (match) {
        case LawyerMatchSuccess():
          result = AssistantMatchSuccess(
            detectedDomain: match.detectedDomain.isEmpty
                ? 'Recommended advocates'
                : match.detectedDomain,
            lawyers: match.lawyers
                .map(AssistantLawyer.fromRecommended)
                .toList(),
          );
        case LawyerMatchClarification():
          result = AssistantMatchClarification(
            question: match.question,
            originalQuery: match.query,
          );
      }
      if (_disposed) return;
      _replaceMessage(
        messageId,
        (item) => item.copyWith(
          isMatching: false,
          matchingResult: result,
          matchingError: null,
        ),
      );
    } catch (error) {
      if (_disposed) return;
      final current = _messageById(messageId);
      if (current != null && current.matchingResult != null) {
        // A result existed already; this was a persistence failure.
        _emit(_state.copyWith(error: _assistantErrorMessage(error)));
      } else {
        _replaceMessage(
          messageId,
          (item) => item.copyWith(
            isMatching: false,
            matchingError: _matchingErrorMessage(error),
          ),
        );
      }
      return;
    }

    try {
      await _persistCurrent();
    } catch (error) {
      if (_disposed) return;
      if (_state.messages.any(
        (item) => item.id == messageId && item.matchingResult != null,
      )) {
        _emit(_state.copyWith(error: _assistantErrorMessage(error)));
      } else {
        _replaceMessage(
          messageId,
          (item) => item.copyWith(
            isMatching: false,
            matchingError: _matchingErrorMessage(error),
          ),
        );
      }
    }
  }

  Future<void> _persistCurrent() {
    return _saveMutex.run(() async {
      final snapshot = _state.messages;
      if (snapshot.length <= 1) return;
      final epoch = _epoch;
      final existingId = _state.chatId;
      final savedId = await savedChats.saveChat(existingId, snapshot);
      if (_disposed || epoch != _epoch) return;
      if (_state.chatId != savedId) {
        _state = _state.copyWith(chatId: savedId);
      }
      await _writeActive(savedId);
      onChatsChanged?.call();
    });
  }

  String _assistantErrorMessage(Object error) {
    if (error is ApiException) {
      final message = error.message.trim();
      if (error.type == ApiErrorType.timeout ||
          error.statusCode == 504 ||
          message.toLowerCase().contains('took too long')) {
        if (message.toLowerCase().contains('took too long')) return message;
        return 'The legal assistant took too long to respond. Your '
            'conversation is still available. Please retry.';
      }
      if (message.isNotEmpty) return message;
    }
    return 'The legal guide is unavailable. Please try again.';
  }

  String _matchingErrorMessage(Object error) {
    if (error is ApiException) {
      if (error.type == ApiErrorType.timeout) {
        return 'The AI matching service is currently unavailable. '
            'Please try again in a moment.';
      }
      final message = error.message.trim();
      if (message.isNotEmpty) return message;
    }
    return 'The AI matching service is temporarily unavailable. '
        'Please try again in a moment.';
  }
}

/// Serializes save requests so an older snapshot can never overwrite a newer
/// one when replies and inline matches finish close together.
class _AsyncMutex {
  Future<void> _tail = Future<void>.value();

  Future<T> run<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    final previous = _tail;
    _tail = previous.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    return completer.future;
  }
}
