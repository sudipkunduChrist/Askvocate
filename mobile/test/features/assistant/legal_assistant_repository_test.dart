import 'dart:convert';
import 'dart:typed_data';

import 'package:askvocate/core/network/api_client.dart';
import 'package:askvocate/core/network/api_exception.dart';
import 'package:askvocate/core/network/token_store.dart';
import 'package:askvocate/features/assistant/data/legal_assistant_repository.dart';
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

void main() {
  group('LegalAssistantRepository', () {
    test(
      'sends the last 12 turns to the AI endpoint without auth and parses',
      () async {
        final adapter = _FakeAdapter(
          (_) => _json({
            'status': 'gathering',
            'reply': 'When did this happen?',
            'follow_up_question': 'Which city?',
            'case_summary': '',
            'lawyer_matching_requested': false,
            'recommendation_query': '',
            'suggested_actions': ['Keep records'],
            'disclaimer': '',
            'provider': 'nvidia:test',
          }),
        );
        final dio = Dio(BaseOptions(baseUrl: 'http://ai.test'))
          ..httpClientAdapter = adapter;
        final api = ApiClient(
          tokenStore: InMemoryTokenStore('secret-token'),
          backendDio: Dio(BaseOptions(baseUrl: 'http://backend.test')),
          aiDio: dio,
        );
        final repository = LegalAssistantRepositoryImpl(api: api);

        final turns = [
          for (var i = 0; i < 15; i++)
            AssistantTurn(
              role: i.isEven ? 'user' : 'assistant',
              content: 'message $i${i == 14 ? ' ${'x' * 4100}' : ''}',
            ),
        ];
        final reply = await repository.send(turns);

        expect(reply.reply, 'When did this happen?');
        expect(reply.followUpQuestion, 'Which city?');
        expect(reply.suggestedActions, ['Keep records']);

        final request = adapter.requests.single;
        expect(request.method, 'POST');
        expect(request.path, '/legal-assistant/chat');
        expect(request.headers.containsKey('Authorization'), isFalse);
        final body = request.data as Map<String, dynamic>;
        final messages = body['messages'] as List<dynamic>;
        expect(messages.length, LegalAssistantRepositoryImpl.maxTurnsSent);
        final first = messages.first as Map<String, dynamic>;
        final last = messages.last as Map<String, dynamic>;
        expect(first['content'], 'message 3');
        expect(last['content'], startsWith('message 14 '));
        expect(
          (last['content'] as String).length,
          LegalAssistantRepositoryImpl.maxContentLength,
        );
      },
    );

    test('surfaces an unexpected or empty response as ApiException', () async {
      final adapter = _FakeAdapter((_) => _json({'status': 'gathering'}));
      final dio = Dio(BaseOptions(baseUrl: 'http://ai.test'))
        ..httpClientAdapter = adapter;
      final api = ApiClient(tokenStore: InMemoryTokenStore(), aiDio: dio);
      final repository = LegalAssistantRepositoryImpl(api: api);

      await expectLater(
        repository.send(const [
          AssistantTurn(role: 'user', content: 'My deposit was withheld.'),
        ]),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            contains('unexpected response'),
          ),
        ),
      );
    });

    test('preserves the AI service detail for provider timeout (504)', () async {
      const detail =
          'The legal assistant took too long to respond. Your conversation is '
          'still available. Please retry.';
      final adapter = _FakeAdapter((_) => _json({'detail': detail}, 504));
      final dio = Dio(BaseOptions(baseUrl: 'http://ai.test'))
        ..httpClientAdapter = adapter;
      final api = ApiClient(tokenStore: InMemoryTokenStore(), aiDio: dio);
      final repository = LegalAssistantRepositoryImpl(api: api);

      await expectLater(
        repository.send(const [
          AssistantTurn(role: 'user', content: 'My deposit was withheld.'),
        ]),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'status', 504)
              .having((error) => error.message, 'message', detail),
        ),
      );
    });
  });
}
