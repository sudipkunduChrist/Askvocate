import 'dart:convert';
import 'dart:typed_data';

import 'package:askvocate/core/network/api_client.dart';
import 'package:askvocate/core/network/api_exception.dart';
import 'package:askvocate/core/network/token_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Captures the last request and returns a canned response.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.onFetch);

  final ResponseBody Function(RequestOptions options) onFetch;
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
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
  group('ApiClient', () {
    test('attaches Bearer token to backend calls', () async {
      final adapter = _FakeAdapter((_) => _json({'success': true}));
      final client = ApiClient(
        tokenStore: InMemoryTokenStore('secret-token'),
        backendDio: Dio()..httpClientAdapter = adapter,
      );

      final result = await client.get('/api/my-documents');

      expect(adapter.lastRequest?.headers['Authorization'], 'Bearer secret-token');
      expect(result, {'success': true});
    });

    test('does not send the app token to the AI service', () async {
      final adapter = _FakeAdapter((_) => _json({'ok': true}));
      final client = ApiClient(
        tokenStore: InMemoryTokenStore('secret-token'),
        aiDio: Dio()..httpClientAdapter = adapter,
      );

      await client.aiPost('/recommend', data: {'query': 'property dispute'});

      expect(adapter.lastRequest?.headers.containsKey('Authorization'), isFalse);
    });

    test('AI GET requests use the long AI receive timeout', () async {
      final adapter = _FakeAdapter((_) => _json({'record_id': 'ADV-1'}));
      final client = ApiClient(
        tokenStore: InMemoryTokenStore('secret-token'),
        aiDio: Dio()..httpClientAdapter = adapter,
      );

      await client.aiGet('/lawyers/ADV-1');

      expect(
        adapter.lastRequest?.receiveTimeout,
        const Duration(seconds: 90),
      );
      expect(adapter.lastRequest?.headers.containsKey('Authorization'), isFalse);
    });

    test('maps Spring error body into ApiException', () async {
      final adapter = _FakeAdapter(
        (_) => _json({'success': false, 'error': 'Invalid credentials'}, 401),
      );
      final client = ApiClient(
        tokenStore: InMemoryTokenStore(),
        backendDio: Dio()..httpClientAdapter = adapter,
      );

      await expectLater(
        client.post('/api/users/login'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', 'Invalid credentials')
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.type, 'type', ApiErrorType.unauthorized),
        ),
      );
    });

    test('falls back to friendly message when server body is empty', () async {
      final adapter = _FakeAdapter((_) => _json({}, 500));
      final client = ApiClient(
        tokenStore: InMemoryTokenStore(),
        backendDio: Dio()..httpClientAdapter = adapter,
      );

      await expectLater(
        client.get('/api/my-documents'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'The server could not complete the request. Please try again.',
          ),
        ),
      );
    });

    test('maps timeouts to a friendly timeout message', () async {
      final adapter = _FakeAdapter((options) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
        );
      });
      final client = ApiClient(
        tokenStore: InMemoryTokenStore(),
        backendDio: Dio()..httpClientAdapter = adapter,
      );

      await expectLater(
        client.get('/api/my-documents'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiErrorType.timeout,
          ),
        ),
      );
    });
  });
}
