import 'dart:convert';
import 'dart:typed_data';

import 'package:askvocate/core/network/api_client.dart';
import 'package:askvocate/core/network/api_exception.dart';
import 'package:askvocate/core/network/token_store.dart';
import 'package:askvocate/features/auth/data/auth_repository_impl.dart';
import 'package:askvocate/features/auth/data/google_sign_in_service.dart';
import 'package:askvocate/features/auth/data/session_store.dart';
import 'package:askvocate/features/auth/domain/auth_repository.dart';
import 'package:askvocate/features/auth/domain/auth_session.dart';
import 'package:askvocate/features/auth/domain/user_role.dart';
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

class _FakeGoogleSignIn implements GoogleSignInService {
  _FakeGoogleSignIn({this.token, this.error});

  String? token;
  Object? error;
  int signOutCalls = 0;

  @override
  Future<String?> getIdToken() async {
    if (error != null) throw error!;
    return token;
  }

  @override
  Future<void> signOut() async => signOutCalls++;
}

ResponseBody _json(Object body, [int status = 200]) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

Map<String, dynamic> _bodyOf(RequestOptions options) {
  final data = options.data;
  if (data is Map) return Map<String, dynamic>.from(data);
  if (data is String) return jsonDecode(data) as Map<String, dynamic>;
  return <String, dynamic>{};
}

class _Harness {
  _Harness({
    required ResponseBody Function(RequestOptions) responder,
    String? token,
    AuthSession? session,
    _FakeGoogleSignIn? google,
  })  : tokenStore = InMemoryTokenStore(token),
        sessionStore = InMemorySessionStore(session),
        google = google ?? _FakeGoogleSignIn() {
    adapter = _FakeAdapter(responder);
    final dio = Dio(BaseOptions(baseUrl: 'http://test'))
      ..httpClientAdapter = adapter;
    final api = ApiClient(tokenStore: tokenStore, backendDio: dio);
    repository = AuthRepositoryImpl(
      api: api,
      tokenStore: tokenStore,
      sessionStore: sessionStore,
      googleSignIn: this.google,
    );
  }

  final InMemoryTokenStore tokenStore;
  final InMemorySessionStore sessionStore;
  final _FakeGoogleSignIn google;
  late final _FakeAdapter adapter;
  late final AuthRepositoryImpl repository;
}

const _storedSession = AuthSession(
  userId: 'u1',
  name: 'Asha',
  email: 'asha@example.com',
  role: UserRole.client,
);

void main() {
  group('AuthRepositoryImpl', () {
    test('signIn stores token and session from the backend response', () async {
      final harness = _Harness(
        responder: (_) => _json({
          'success': true,
          'message': 'Login successful',
          'role': 'CLIENT',
          'user': {
            'id': 'u1',
            'name': 'Asha',
            'email': 'asha@example.com',
            'provider': 'LOCAL',
            'passwordHash': r'$2a$10$neverStoreMe',
          },
          'appToken': 'tok-123',
        }),
      );

      final session = await harness.repository.signIn(
        email: '  asha@example.com ',
        password: 'secret1',
      );

      expect(session.userId, 'u1');
      expect(session.role, UserRole.client);
      expect(session.authProvider, 'LOCAL');
      expect(await harness.tokenStore.read(), 'tok-123');
      expect(harness.sessionStore.value, session);
      final request = harness.adapter.requests.single;
      expect(request.path, '/api/users/login');
      expect(_bodyOf(request), {
        'email': 'asha@example.com',
        'password': 'secret1',
      });
    });

    test('signIn surfaces HTTP 200 success:false errors without storing a token',
        () async {
      final harness = _Harness(
        responder: (_) => _json({
          'success': false,
          'error': 'Invalid email/phone or password',
        }),
      );

      await expectLater(
        harness.repository.signIn(email: 'asha@example.com', password: 'wrong'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Invalid email/phone or password',
          ),
        ),
      );
      expect(await harness.tokenStore.read(), isNull);
      expect(harness.sessionStore.value, isNull);
    });

    test('signUpClient posts to the client endpoint and defaults to CLIENT',
        () async {
      final harness = _Harness(
        responder: (_) => _json({
          'success': true,
          'message': 'Client registered successfully',
          'user': {'id': 'c1', 'name': 'Ravi', 'email': 'ravi@example.com'},
          'appToken': 'tok-client',
        }),
      );

      final session = await harness.repository.signUpClient(
        name: ' Ravi ',
        email: 'ravi@example.com',
        password: 'secret1',
        confirmPassword: 'secret1',
      );

      expect(session.role, UserRole.client);
      expect(session.userId, 'c1');
      expect(await harness.tokenStore.read(), 'tok-client');
      final request = harness.adapter.requests.single;
      expect(request.path, '/api/users/register/client');
      expect(_bodyOf(request), {
        'name': 'Ravi',
        'email': 'ravi@example.com',
        'password': 'secret1',
        'confirmPassword': 'secret1',
      });
    });

    test('signUpLawyer routes experienced lawyers to their endpoint', () async {
      final harness = _Harness(
        responder: (_) => _json({
          'success': true,
          'user': {'id': 'l1', 'name': 'Meera', 'email': 'meera@example.com'},
          'appToken': 'tok-lawyer',
        }),
      );

      final session = await harness.repository.signUpLawyer(
        role: UserRole.lawyerExperienced,
        name: 'Meera',
        email: 'meera@example.com',
        password: 'secret1',
        confirmPassword: 'secret1',
      );

      expect(session.role, UserRole.lawyerExperienced);
      expect(
        harness.adapter.requests.single.path,
        '/api/users/register/lawyer/experienced',
      );
    });

    test('signInWithGoogle sends idToken + targetRole and marks session GOOGLE',
        () async {
      final google = _FakeGoogleSignIn(token: 'google-id-token');
      final harness = _Harness(
        google: google,
        responder: (_) => _json({
          'success': true,
          'message': 'Account created with Google',
          'role': 'LAWYER_FRESHER',
          'user': {
            'id': 'l2',
            'name': 'Kabir',
            'email': 'kabir@example.com',
            'provider': 'GOOGLE',
          },
          'appToken': 'tok-google',
          'profileImageUrl': 'https://example.com/pic.png',
        }),
      );

      final session = await harness.repository.signInWithGoogle(
        targetRole: UserRole.lawyerFresher,
      );

      expect(session, isNotNull);
      expect(session!.role, UserRole.lawyerFresher);
      expect(session.authProvider, 'GOOGLE');
      expect(session.profileImageUrl, 'https://example.com/pic.png');
      expect(await harness.tokenStore.read(), 'tok-google');
      final request = harness.adapter.requests.single;
      expect(request.path, '/api/users/auth/google');
      expect(_bodyOf(request), {
        'idToken': 'google-id-token',
        'targetRole': 'LAWYER_FRESHER',
      });
    });

    test('signInWithGoogle without targetRole sends only the idToken',
        () async {
      final google = _FakeGoogleSignIn(token: 'google-id-token');
      final harness = _Harness(
        google: google,
        responder: (_) => _json({
          'success': true,
          'message': 'Login successful',
          'role': 'CLIENT',
          'user': {
            'id': 'c1',
            'name': 'Asha',
            'email': 'asha@example.com',
            'provider': 'GOOGLE',
          },
          'appToken': 'tok-google',
        }),
      );

      final session = await harness.repository.signInWithGoogle();

      expect(session?.role, UserRole.client);
      expect(_bodyOf(harness.adapter.requests.single), {
        'idToken': 'google-id-token',
      });
    });

    test('Google sign-in surfaces the sign-up-required error for unknown accounts',
        () async {
      final google = _FakeGoogleSignIn(token: 'google-id-token');
      final harness = _Harness(
        google: google,
        responder: (_) => _json({
          'success': false,
          'error':
              'No Askvocate account exists for this Google email. Please sign up first.',
        }, 401),
      );

      await expectLater(
        harness.repository.signInWithGoogle(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('sign up first'),
          ),
        ),
      );
      expect(await harness.tokenStore.read(), isNull);
    });

    test('signInWithGoogle returns null and makes no network call on cancel',
        () async {
      final harness = _Harness(
        google: _FakeGoogleSignIn(),
        responder: (_) => _json({'success': true}),
      );

      final session = await harness.repository.signInWithGoogle();

      expect(session, isNull);
      expect(harness.adapter.requests, isEmpty);
      expect(await harness.tokenStore.read(), isNull);
    });

    test('signInWithGoogle maps picker failures to ApiException', () async {
      final harness = _Harness(
        google: _FakeGoogleSignIn(
          error: const GoogleSignInFailure('Google sign-in failed.'),
        ),
        responder: (_) => _json({'success': true}),
      );

      await expectLater(
        harness.repository.signInWithGoogle(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Google sign-in failed.',
          ),
        ),
      );
    });

    test('validateSession maps server responses', () async {
      Future<SessionValidation> validateWith(
        ResponseBody Function(RequestOptions) responder, {
        String? token = 'tok-123',
      }) {
        return _Harness(responder: responder, token: token)
            .repository
            .validateSession();
      }

      expect(
        await validateWith((_) => _json({'success': true}, 200)),
        SessionValidation.valid,
      );
      expect(
        await validateWith((_) => _json({'error': 'Session expired'}, 401)),
        SessionValidation.invalid,
      );
      expect(
        await validateWith((_) => _json({'error': 'Account not found'}, 404)),
        SessionValidation.invalid,
      );
      expect(
        await validateWith((options) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }),
        SessionValidation.unavailable,
      );
      expect(
        await validateWith((_) => _json({'success': true}), token: null),
        SessionValidation.invalid,
      );
    });

    test('signOut clears local credentials, revokes the token and signs out of Google',
        () async {
      final google = _FakeGoogleSignIn();
      final harness = _Harness(
        google: google,
        token: 'tok-123',
        session: _storedSession,
        responder: (_) => _json({'success': true}),
      );

      await harness.repository.signOut();

      expect(await harness.tokenStore.read(), isNull);
      expect(harness.sessionStore.value, isNull);
      expect(google.signOutCalls, 1);

      final logout = harness.adapter.requests
          .singleWhere((r) => r.path == '/api/users/logout');
      expect(logout.method, 'POST');
      expect(logout.headers['Authorization'], 'Bearer tok-123');
    });

    test('signOut still completes locally when the logout endpoint is unreachable',
        () async {
      final google = _FakeGoogleSignIn();
      final harness = _Harness(
        google: google,
        token: 'tok-123',
        session: _storedSession,
        responder: (options) {
          if (options.path == '/api/users/logout') {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            );
          }
          return _json({'success': true});
        },
      );

      await harness.repository.signOut();

      expect(await harness.tokenStore.read(), isNull);
      expect(harness.sessionStore.value, isNull);
      expect(google.signOutCalls, 1);
    });
  });
}
