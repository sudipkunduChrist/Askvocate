import 'dart:convert';
import 'dart:typed_data';

import 'package:askvocate/core/network/api_client.dart';
import 'package:askvocate/core/network/token_store.dart';
import 'package:askvocate/features/assistant/data/saved_ai_chat_repository.dart';
import 'package:askvocate/features/assistant/domain/assistant_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.onFetch);

  final ResponseBody Function(RequestOptions options) onFetch;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return onFetch(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, [int status = 200]) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

({SavedAiChatRepositoryImpl repository, _FakeAdapter adapter}) _repo(
  ResponseBody Function(RequestOptions) responder,
) {
  final adapter = _FakeAdapter(responder);
  final dio = Dio(BaseOptions(baseUrl: 'http://backend.test'))
    ..httpClientAdapter = adapter;
  final api = ApiClient(
    tokenStore: InMemoryTokenStore('token-1'),
    backendDio: dio,
  );
  return (repository: SavedAiChatRepositoryImpl(api: api), adapter: adapter);
}

void main() {
  group('SavedAiChatRepository', () {
    test('lists account-owned chats with parsed dates and counts', () async {
      final harness = _repo(
        (_) => _json({
          'items': [
            {
              'id': 'c1',
              'title': 'My landlord kept my deposit',
              'createdAt': '2026-12-20T10:00:00Z',
              'updatedAt': '2026-12-21T11:30:00Z',
              'messageCount': 4,
            },
            {'id': '', 'title': 'ignored'},
          ],
          'total': 2,
        }),
      );

      final chats = await harness.repository.listChats();
      expect(chats.length, 1);
      expect(chats.single.id, 'c1');
      expect(chats.single.title, 'My landlord kept my deposit');
      expect(chats.single.messageCount, 4);
      expect(
        chats.single.updatedAtMillis,
        DateTime.utc(2026, 12, 21, 11, 30).millisecondsSinceEpoch,
      );
      expect(harness.adapter.requests.single.path, '/api/ai-chats');
      expect(
        harness.adapter.requests.single.headers['Authorization'],
        'Bearer token-1',
      );
    });

    test(
      'loads a saved chat including legacy inline matching results',
      () async {
        final harness = _repo(
          (_) => _json({
            'id': 'c1',
            'messages': [
              {
                'id': 'welcome',
                'role': 'assistant',
                'content': 'Welcome',
                'timestamp': '9:15 PM',
              },
              {
                'id': 'u1',
                'role': 'user',
                'content': 'My landlord withheld my deposit.',
                'timestamp': '9:16 PM',
              },
              {
                'id': 'a1',
                'role': 'assistant',
                'content': 'Find lawyers in this chat.',
                'timestamp': '9:16 PM',
                'recommendationQuery': 'Deposit dispute in Pune.',
                'matchingResult': {
                  'type': 'success',
                  'detectedDomain': 'Property & Land',
                  'lawyers': [
                    {
                      'id': 'ADV-1',
                      'name': 'Adv. Nidhi Bose',
                      'specialty': 'Property Law',
                      'rating': 4.4,
                      'reviewCount': 0,
                      'location': 'Raipur',
                      'bio': '',
                      'yearsExperience': 18,
                      'isVerified': true,
                      'consultationFee': 5000,
                    },
                  ],
                },
              },
            ],
          }),
        );

        final messages = await harness.repository.loadChat('c1');
        expect(harness.adapter.requests.single.method, 'GET');
        expect(harness.adapter.requests.single.path, '/api/ai-chats/c1');
        expect(messages.length, 3);
        expect(messages[1].isUser, isTrue);
        final assistant = messages[2];
        expect(assistant.recommendationQuery, 'Deposit dispute in Pune.');
        final result = assistant.matchingResult as AssistantMatchSuccess;
        expect(result.detectedDomain, 'Property & Land');
        expect(result.lawyers.single.name, 'Adv. Nidhi Bose');
        expect(result.lawyers.single.location, 'Raipur');
      },
    );

    test(
      'creates with POST and updates with PUT using persisted message shape',
      () async {
        final harness = _repo((options) {
          if (options.method == 'POST') {
            return _json({'id': 'new-chat'});
          }
          return _json({'id': 'existing-chat'});
        });

        final messages = [
          assistantWelcomeMessage(now: DateTime(2026, 1, 1, 9, 15)),
          const AssistantMessage(
            id: 'u1',
            text: 'My deposit was withheld.',
            timestamp: '9:16 PM',
            isUser: true,
          ),
          const AssistantMessage(
            id: 'a1',
            text: 'Keep the agreement.',
            timestamp: '9:17 PM',
            isUser: false,
            recommendationQuery: 'Deposit dispute.',
            matchingResult: AssistantMatchClarification(
              question: 'Which city?',
              originalQuery: 'Deposit dispute.',
            ),
            matchingError: 'Try again',
          ),
        ];

        final created = await harness.repository.saveChat(null, messages);
        expect(created, 'new-chat');
        final updated = await harness.repository.saveChat(
          'existing-chat',
          messages,
        );
        expect(updated, 'existing-chat');

        expect(harness.adapter.requests[0].method, 'POST');
        expect(harness.adapter.requests[0].path, '/api/ai-chats');
        expect(harness.adapter.requests[1].method, 'PUT');
        expect(harness.adapter.requests[1].path, '/api/ai-chats/existing-chat');

        final body = harness.adapter.requests[0].data as Map<String, dynamic>;
        final saved = body['messages'] as List<dynamic>;
        expect(saved.length, 3);
        final first = saved.first as Map<String, dynamic>;
        final second = saved[1] as Map<String, dynamic>;
        final third = saved[2] as Map<String, dynamic>;
        expect(first['id'], 'welcome');
        expect(first['role'], 'assistant');
        expect(second['role'], 'user');
        expect(third['recommendationQuery'], 'Deposit dispute.');
        expect(third['matchingError'], 'Try again');
        expect(third['matchingResult'], {
          'type': 'clarification',
          'question': 'Which city?',
          'originalQuery': 'Deposit dispute.',
        });
      },
    );

    test('deletes a chat with DELETE', () async {
      final harness = _repo((_) => ResponseBody.fromString('', 204));
      await harness.repository.deleteChat('c1');
      expect(harness.adapter.requests.single.method, 'DELETE');
      expect(harness.adapter.requests.single.path, '/api/ai-chats/c1');
    });
  });
}
