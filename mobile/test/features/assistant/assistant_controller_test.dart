import 'package:askvocate/core/network/api_exception.dart';
import 'package:askvocate/features/assistant/application/assistant_controller.dart';
import 'package:askvocate/features/assistant/data/active_chat_store.dart';
import 'package:askvocate/features/assistant/data/legal_assistant_repository.dart';
import 'package:askvocate/features/assistant/data/saved_ai_chat_repository.dart';
import 'package:askvocate/features/assistant/domain/assistant_models.dart';
import 'package:askvocate/features/lawyers/data/lawyer_discovery_repository.dart';
import 'package:askvocate/features/lawyers/domain/lawyer_models.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAssistantRepository implements LegalAssistantRepository {
  final List<Object> responses = [];
  final List<List<AssistantTurn>> requests = [];

  @override
  Future<AssistantReply> send(List<AssistantTurn> turns) async {
    requests.add(List.of(turns));
    if (responses.isEmpty) {
      throw StateError('No fake AI response configured');
    }
    final next = responses.removeAt(0);
    if (next is Exception) throw next;
    return next as AssistantReply;
  }
}

class _FakeDiscovery implements LawyerDiscoveryRepository {
  final List<Object> responses = [];
  final List<String> queries = [];
  final List<bool> recordHistoryFlags = [];

  @override
  Future<LawyerMatchResult> match(
    String query, {
    bool recordInSearchHistory = true,
  }) async {
    queries.add(query);
    recordHistoryFlags.add(recordInSearchHistory);
    if (responses.isEmpty) {
      throw StateError('No fake matching response configured');
    }
    final next = responses.removeAt(0);
    if (next is Exception) throw next;
    return next as LawyerMatchResult;
  }

  @override
  Future<LawyerProfile> fetchProfile(String recordId) async =>
      throw UnimplementedError();
}

class _FakeSavedChats implements SavedAiChatRepository {
  final Map<String, List<AssistantMessage>> chats = {};
  final List<({String? chatId, List<AssistantMessage> messages})> saveCalls =
      [];
  final List<String> deleted = [];
  int _nextId = 1;
  int _saveAttempts = 0;
  int? failSaveAtCall;
  Object saveError = const ApiException(
    message: 'Could not save your chat. Please retry.',
  );
  Object? nextLoadError;

  @override
  Future<List<AssistantChatSummary>> listChats() async => [
    for (final entry in chats.entries)
      AssistantChatSummary(
        id: entry.key,
        title: entry.value.lastOrNull?.text ?? 'Chat',
        updatedAtMillis: 1000,
        messageCount: entry.value.length,
      ),
  ];

  @override
  Future<List<AssistantMessage>> loadChat(String chatId) async {
    if (nextLoadError != null) {
      final error = nextLoadError!;
      nextLoadError = null;
      throw error;
    }
    final messages = chats[chatId];
    if (messages == null) {
      throw const ApiException(
        message: 'The requested item was not found.',
        statusCode: 404,
      );
    }
    return List.of(messages);
  }

  @override
  Future<String> saveChat(
    String? chatId,
    List<AssistantMessage> messages,
  ) async {
    _saveAttempts++;
    saveCalls.add((chatId: chatId, messages: List.of(messages)));
    if (failSaveAtCall == _saveAttempts) {
      failSaveAtCall = null;
      throw saveError;
    }
    final id = chatId ?? 'chat-${_nextId++}';
    chats[id] = List.of(messages);
    return id;
  }

  @override
  Future<void> deleteChat(String chatId) async {
    deleted.add(chatId);
    chats.remove(chatId);
  }
}

class _Harness {
  _Harness() {
    controller = AssistantController(
      assistantRepository: ai,
      discoveryRepository: discovery,
      savedChats: saved,
      activeChatStore: active,
      userId: 'u1',
      onChatsChanged: () => chatListInvalidations++,
    );
  }

  final ai = _FakeAssistantRepository();
  final discovery = _FakeDiscovery();
  final saved = _FakeSavedChats();
  final active = InMemoryActiveAssistantChatStore();
  late final AssistantController controller;
  int chatListInvalidations = 0;

  List<AssistantMessage> get messages => controller.state.messages;

  AssistantMessage get last => controller.state.messages.last;
}

const _userText = 'My landlord withheld my rental deposit in Pune.';
const _caseQuery = 'Rental deposit dispute in Pune.';

AssistantReply _reply({
  String status = 'ready',
  String reply = 'Keep your rent agreement and payment proof.',
  String followUp = '',
  String summary = _caseQuery,
  bool requested = false,
  String query = '',
  List<String> actions = const [],
}) {
  return AssistantReply(
    status: status,
    reply: reply,
    followUpQuestion: followUp,
    caseSummary: summary,
    lawyerMatchingRequested: requested,
    recommendationQuery: query,
    suggestedActions: actions,
    disclaimer: '',
    provider: 'test',
  );
}

const _recommendedLawyer = RecommendedLawyer(
  id: 'ADV-1',
  name: 'Adv. Nidhi Bose',
  city: 'Raipur',
  primaryPractice: 'Property Law',
  secondaryPractice: 'Contract Law',
  experienceLevel: '18 years',
  yearsExperience: 18,
  rating: 4.4,
  consultationFee: 5000,
  matchType: 'primary',
);

void main() {
  group('AssistantController messaging', () {
    test(
      'rejects messages shorter than 3 or longer than 4000 characters',
      () async {
        final h = _Harness();
        await h.controller.send('  hi  ');
        await h.controller.send('x' * 4001);

        expect(h.ai.requests, isEmpty);
        expect(h.messages.length, 1);
        expect(h.controller.state.loading, isFalse);
        expect(h.saved.saveCalls, isEmpty);
      },
    );

    test(
      'sends turns, composes reply and persists new chat with POST then PUT',
      () async {
        final h = _Harness();
        h.ai.responses.add(
          _reply(
            reply:
                'Keep the agreement.\n\nThis is general information, '
                'not legal advice.',
            followUp: 'When did you vacate?',
            actions: const ['Collect receipts'],
          ),
        );

        await h.controller.send('  $_userText  ');

        expect(h.ai.requests.single.length, 1);
        expect(h.ai.requests.single.single.role, 'user');
        expect(h.ai.requests.single.single.content, _userText);

        expect(h.messages.length, 3);
        expect(h.messages[0].id, AssistantMessage.welcomeId);
        expect(h.messages[1].isUser, isTrue);
        expect(h.messages[1].text, _userText);
        expect(
          h.messages[2].text,
          'Keep the agreement.\n\nWhen did you vacate?'
          '\n\nSuggested next steps:\n• Collect receipts',
        );
        expect(h.messages[2].recommendationQuery, _caseQuery);
        expect(h.controller.state.loading, isFalse);
        expect(h.controller.state.error, isNull);
        expect(h.controller.state.chatId, 'chat-1');

        expect(h.saved.saveCalls.length, 2);
        expect(h.saved.saveCalls[0].chatId, isNull);
        expect(h.saved.saveCalls[0].messages.length, 2);
        expect(h.saved.saveCalls[1].chatId, 'chat-1');
        expect(h.saved.saveCalls[1].messages.length, 3);
        expect(await h.active.read('u1'), 'chat-1');
        expect(h.chatListInvalidations, 2);
      },
    );

    test(
      'provider timeout shows retry message and retry does not duplicate user',
      () async {
        final h = _Harness();
        h.ai.responses.add(
          const ApiException(
            message: 'The request timed out.',
            type: ApiErrorType.timeout,
          ),
        );

        await h.controller.send(_userText);
        expect(
          h.controller.state.error,
          'The legal assistant took too long to respond. Your conversation '
          'is still available. Please retry.',
        );
        expect(h.controller.state.loading, isFalse);
        expect(h.messages.length, 2);
        expect(h.saved.saveCalls.length, 1);

        h.ai.responses.add(_reply());
        await h.controller.retry();

        expect(h.controller.state.error, isNull);
        expect(h.controller.state.loading, isFalse);
        expect(h.messages.where((message) => message.isUser).length, 1);
        expect(h.messages.length, 3);
        expect(h.ai.requests.length, 2);
        expect(h.saved.chats['chat-1']!.length, 3);
      },
    );

    test(
      'save failure after reply keeps reply and retry persists without AI call',
      () async {
        final h = _Harness();
        h.saved.failSaveAtCall = 2;
        h.ai.responses.add(_reply());

        await h.controller.send(_userText);

        expect(h.ai.requests.length, 1);
        expect(
          h.controller.state.error,
          'Could not save your chat. Please retry.',
        );
        expect(h.messages.length, 3);
        expect(h.messages.last.isUser, isFalse);

        await h.controller.retry();

        expect(h.controller.state.error, isNull);
        expect(h.controller.state.loading, isFalse);
        expect(h.ai.requests.length, 1);
        expect(h.saved.chats['chat-1']!.length, 3);
        expect(await h.active.read('u1'), 'chat-1');
      },
    );
  });

  group('AssistantController saved chats', () {
    test('resumeActiveChat loads the remembered conversation', () async {
      final h = _Harness();
      h.saved.chats['c1'] = [
        assistantWelcomeMessage(),
        const AssistantMessage(
          id: 'u1',
          text: _userText,
          timestamp: '9:16 PM',
          isUser: true,
        ),
        const AssistantMessage(
          id: 'a1',
          text: 'Keep the agreement.',
          timestamp: '9:17 PM',
          isUser: false,
        ),
      ];
      await h.active.write('u1', 'c1');

      await h.controller.resumeActiveChat();

      expect(h.controller.state.chatId, 'c1');
      expect(h.controller.state.openingChat, isFalse);
      expect(h.messages.length, 3);
      expect(h.controller.state.error, isNull);
      expect(h.ai.requests, isEmpty);
    });

    test(
      'openChat flags a dangling user message and retry completes it',
      () async {
        final h = _Harness();
        h.saved.chats['c2'] = [
          assistantWelcomeMessage(),
          const AssistantMessage(
            id: 'u1',
            text: _userText,
            timestamp: '9:16 PM',
            isUser: true,
          ),
        ];

        await h.controller.openChat('c2');
        expect(
          h.controller.state.error,
          'The last message has no reply yet. Tap Retry.',
        );
        expect(h.messages.length, 2);
        expect(h.controller.state.chatId, 'c2');

        h.ai.responses.add(_reply());
        await h.controller.retry();

        expect(h.controller.state.error, isNull);
        expect(h.messages.length, 3);
        expect(h.messages.last.isUser, isFalse);
        expect(h.saved.saveCalls.last.chatId, 'c2');
        expect(h.ai.requests.single.single.content, _userText);
      },
    );

    test('openChat failure offers retry which reloads the chat', () async {
      final h = _Harness();
      h.saved.nextLoadError = const ApiException(message: 'Backend is down.');
      h.saved.chats['c3'] = [
        assistantWelcomeMessage(),
        const AssistantMessage(
          id: 'a1',
          text: 'Stored reply',
          timestamp: '9:16 PM',
          isUser: false,
        ),
      ];

      await h.controller.openChat('c3');
      expect(h.controller.state.error, 'Backend is down.');
      expect(h.controller.state.openingChat, isFalse);
      expect(h.controller.state.chatId, isNull);
      expect(h.chatListInvalidations, 0);

      await h.controller.retry();
      expect(h.controller.state.error, isNull);
      expect(h.controller.state.chatId, 'c3');
      expect(h.messages.length, 2);
      expect(h.messages.last.text, 'Stored reply');
      expect(await h.active.read('u1'), 'c3');
    });

    test(
      'newChat resets to welcome and clears the remembered active chat',
      () async {
        final h = _Harness();
        h.ai.responses.add(_reply());
        await h.controller.send(_userText);
        expect(h.controller.state.chatId, 'chat-1');
        expect(await h.active.read('u1'), 'chat-1');

        h.controller.newChat();

        expect(h.controller.state.chatId, isNull);
        expect(h.messages.length, 1);
        expect(h.messages.single.id, AssistantMessage.welcomeId);
        expect(await h.active.read('u1'), isNull);
      },
    );
  });

  group('AssistantController inline matching', () {
    Future<_Harness> harnessWithMatchingReply() async {
      final h = _Harness();
      h.ai.responses.add(
        _reply(
          status: 'gathering',
          reply: 'Tap Find matching lawyers to see advocates in this chat.',
          summary: '',
          requested: true,
          query: _caseQuery,
        ),
      );
      await h.controller.send(_userText);
      return h;
    }

    test(
      'successful match does not record search history and persists result',
      () async {
        final h = await harnessWithMatchingReply();
        final replyId = h.last.id;
        h.discovery.responses.add(
          const LawyerMatchSuccess(
            query: _caseQuery,
            detectedDomain: 'Property & Land',
            classificationReason: 'Matched to property.',
            lawyers: [_recommendedLawyer],
          ),
        );

        await h.controller.findLawyers(replyId);

        expect(h.discovery.queries, [_caseQuery]);
        expect(h.discovery.recordHistoryFlags, [false]);
        final updated = h.messages.last;
        expect(updated.isMatching, isFalse);
        expect(updated.matchingError, isNull);
        final result = updated.matchingResult as AssistantMatchSuccess;
        expect(result.detectedDomain, 'Property & Land');
        expect(result.lawyers.single.name, 'Adv. Nidhi Bose');
        expect(result.lawyers.single.location, 'Raipur');
        expect(result.lawyers.single.specialty, 'Property Law');
        final savedLawyer =
            (h.saved.chats['chat-1']!.last.matchingResult
                    as AssistantMatchSuccess)
                .lawyers
                .single;
        expect(savedLawyer.id, 'ADV-1');
      },
    );

    test(
      'clarification answer appends to original query and re-matches',
      () async {
        final h = await harnessWithMatchingReply();
        final replyId = h.last.id;
        h.discovery.responses.add(
          const LawyerMatchClarification(
            query: _caseQuery,
            question: 'Which city?',
          ),
        );

        await h.controller.findLawyers(replyId);
        final clarification =
            h.messages.last.matchingResult as AssistantMatchClarification;
        expect(clarification.question, 'Which city?');
        expect(clarification.originalQuery, _caseQuery);
        expect(h.discovery.queries, [_caseQuery]);

        // Blank answers are ignored by the model helper.
        await h.controller.findLawyers(replyId, clarificationAnswer: ' ');
        expect(h.discovery.queries.length, 1);

        h.discovery.responses.add(
          const LawyerMatchSuccess(
            query: '$_caseQuery\nClarification: Pune',
            detectedDomain: 'Property & Land',
            classificationReason: '',
            lawyers: [_recommendedLawyer],
          ),
        );
        await h.controller.findLawyers(replyId, clarificationAnswer: 'Pune');

        expect(h.discovery.queries, [
          _caseQuery,
          '$_caseQuery\nClarification: Pune',
        ]);
        expect(h.messages.last.matchingResult, isA<AssistantMatchSuccess>());
      },
    );

    test('matching failure stays inline and can be retried', () async {
      final h = await harnessWithMatchingReply();
      final replyId = h.last.id;
      h.discovery.responses.add(
        const ApiException(
          message: 'The AI matching service is currently unavailable.',
          type: ApiErrorType.network,
        ),
      );

      await h.controller.findLawyers(replyId);
      expect(h.controller.state.error, isNull);
      expect(
        h.messages.last.matchingError,
        'The AI matching service is currently unavailable.',
      );
      expect(h.messages.last.matchingResult, isNull);
      expect(h.messages.last.recommendationQuery, _caseQuery);

      h.discovery.responses.add(
        const LawyerMatchSuccess(
          query: _caseQuery,
          detectedDomain: 'Property & Land',
          classificationReason: '',
          lawyers: [_recommendedLawyer],
        ),
      );
      await h.controller.findLawyers(replyId);
      expect(h.messages.last.matchingError, isNull);
      expect(h.messages.last.matchingResult, isA<AssistantMatchSuccess>());
      expect(h.discovery.queries, [_caseQuery, _caseQuery]);
    });

    test(
      'save failure after a successful match surfaces top-level retry',
      () async {
        final h = await harnessWithMatchingReply();
        final replyId = h.last.id;
        h.discovery.responses.add(
          const LawyerMatchSuccess(
            query: _caseQuery,
            detectedDomain: 'Property & Land',
            classificationReason: '',
            lawyers: [_recommendedLawyer],
          ),
        );
        h.saved.failSaveAtCall = h.saved.saveCalls.length + 1;

        await h.controller.findLawyers(replyId);

        expect(h.messages.last.matchingResult, isA<AssistantMatchSuccess>());
        expect(
          h.controller.state.error,
          'Could not save your chat. Please retry.',
        );

        await h.controller.retry();
        expect(h.controller.state.error, isNull);
        expect(h.discovery.queries.length, 1);
        expect(
          (h.saved.chats['chat-1']!.last.matchingResult
                  as AssistantMatchSuccess)
              .lawyers
              .single
              .id,
          'ADV-1',
        );
      },
    );
  });
}
