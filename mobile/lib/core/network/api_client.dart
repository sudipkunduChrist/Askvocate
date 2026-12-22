import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import 'api_exception.dart';
import 'token_store.dart';

/// Thin wrapper around two Dio instances:
///  * backend — Spring Boot API, always sends `Authorization: Bearer <token>`
///  * AI — FastAPI service, never receives the app token
///
/// All failures are converted to [ApiException] with a user-friendly message.
class ApiClient {
  ApiClient({required TokenStore tokenStore, Dio? backendDio, Dio? aiDio}) {
    _backend = backendDio ?? Dio(_baseOptions(AppConfig.apiBaseUrl));
    _ai = aiDio ?? Dio(_baseOptions(AppConfig.aiBaseUrl));
    _backend.interceptors.addAll([
      _AuthInterceptor(tokenStore),
      _SafeLogInterceptor(),
    ]);
    _ai.interceptors.add(_SafeLogInterceptor());
  }

  late final Dio _backend;
  late final Dio _ai;

  static BaseOptions _baseOptions(String baseUrl) => BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        sendTimeout: AppConfig.connectTimeout,
        responseType: ResponseType.json,
        headers: const {'Accept': 'application/json'},
        contentType: Headers.jsonContentType,
      );

  // ── Backend requests ────────────────────────────────────────────────

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Duration? receiveTimeout,
  }) {
    return _run(
      () => _backend.get(
        path,
        queryParameters: queryParameters,
        options: _timeouts(receiveTimeout),
      ),
    );
  }

  Future<dynamic> post(
    String path, {
    Object? data,
    Duration? receiveTimeout,
    Map<String, String>? headers,
  }) {
    return _run(
      () => _backend.post(
        path,
        data: data,
        options: Options(
          receiveTimeout: receiveTimeout,
          headers: headers,
        ),
      ),
    );
  }

  Future<dynamic> put(String path, {Object? data}) {
    return _run(() => _backend.put(path, data: data));
  }

  Future<dynamic> delete(String path) {
    return _run(() => _backend.delete(path));
  }

  Future<dynamic> postMultipart(
    String path, {
    required FormData formData,
    Duration? receiveTimeout,
  }) {
    return _run(
      () => _backend.post(
        path,
        data: formData,
        options: _timeouts(receiveTimeout ?? AppConfig.uploadTimeout),
      ),
    );
  }

  // ── AI service requests (no auth header) ────────────────────────────

  Future<dynamic> aiGet(String path) {
    return _run(
      () => _ai.get(
        path,
        options: Options(receiveTimeout: AppConfig.aiReceiveTimeout),
      ),
      isAi: true,
    );
  }

  Future<dynamic> aiPost(String path, {Object? data}) {
    return _run(
      () => _ai.post(
        path,
        data: data,
        options: Options(receiveTimeout: AppConfig.aiReceiveTimeout),
      ),
      isAi: true,
    );
  }

  Options? _timeouts(Duration? receiveTimeout) {
    if (receiveTimeout == null) return null;
    return Options(receiveTimeout: receiveTimeout);
  }

  Future<dynamic> _run(
    Future<Response<dynamic>> Function() request, {
    bool isAi = false,
  }) async {
    try {
      final response = await request();
      return _normalize(response.data);
    } on DioException catch (error) {
      throw _toApiException(error, isAi: isAi);
    } catch (_) {
      throw const ApiException(
        message: 'Something went wrong. Please try again.',
      );
    }
  }

  dynamic _normalize(dynamic data) {
    if (data is String) {
      final text = data.trim();
      if (text.isEmpty) return null;
      try {
        return jsonDecode(text);
      } catch (_) {
        return text;
      }
    }
    return data;
  }

  ApiException _toApiException(DioException error, {required bool isAi}) {
    const unreachable = 'Could not reach the server. Check your connection and try again.';
    const tooSlow = 'The server took too long to respond. Please try again.';

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return ApiException(
          message: isAi
              ? 'The AI service took too long to respond. Please try again.'
              : tooSlow,
          type: ApiErrorType.timeout,
        );
      case DioExceptionType.connectionError:
      case DioExceptionType.badCertificate:
        return ApiException(message: unreachable, type: ApiErrorType.network);
      case DioExceptionType.cancel:
        return const ApiException(
          message: 'Request was cancelled.',
          type: ApiErrorType.cancelled,
        );
      case DioExceptionType.badResponse:
        return _fromResponse(error.response);
      case DioExceptionType.unknown:
        return ApiException(message: unreachable, type: ApiErrorType.network);
    }
  }

  ApiException _fromResponse(Response<dynamic>? response) {
    final status = response?.statusCode;
    final serverMessage = _extractServerMessage(response?.data);
    if (serverMessage != null) {
      return ApiException(
        message: serverMessage,
        statusCode: status,
        type: _typeForStatus(status),
      );
    }
    switch (status) {
      case 400:
      case 422:
        return ApiException(
          message: 'The request could not be completed. Please check your input.',
          statusCode: status,
          type: ApiErrorType.badRequest,
        );
      case 401:
      case 403:
        return ApiException(
          message: 'Your session expired. Please sign in again.',
          statusCode: status,
          type: _typeForStatus(status),
        );
      case 404:
        return ApiException(
          message: 'The requested item was not found.',
          statusCode: status,
          type: ApiErrorType.notFound,
        );
      default:
        if (status != null && status >= 500) {
          return ApiException(
            message: 'The server could not complete the request. Please try again.',
            statusCode: status,
            type: ApiErrorType.server,
          );
        }
        return ApiException(
          message: 'Request failed ($status). Please try again.',
          statusCode: status,
        );
    }
  }

  ApiErrorType _typeForStatus(int? status) => switch (status) {
        400 || 422 => ApiErrorType.badRequest,
        401 => ApiErrorType.unauthorized,
        403 => ApiErrorType.forbidden,
        404 => ApiErrorType.notFound,
        final int code when code >= 500 => ApiErrorType.server,
        _ => ApiErrorType.unknown,
      };

  /// Spring errors use `error` or `message`; FastAPI uses `detail`.
  String? _extractServerMessage(dynamic data) {
    if (data is Map) {
      for (final key in const ['error', 'message', 'detail']) {
        final value = data[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
        if (value is Map) {
          final nested = value['message'];
          if (nested is String && nested.trim().isNotEmpty) return nested.trim();
        }
      }
    }
    return null;
  }
}

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this._tokenStore);

  final TokenStore _tokenStore;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _tokenStore.read();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}

/// Logs only method/path/status in debug builds — never headers or bodies,
/// so tokens and sensitive document payloads never reach the log.
class _SafeLogInterceptor extends Interceptor {
  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint(
        'HTTP ${response.requestOptions.method} ${response.requestOptions.path} '
        '→ ${response.statusCode}',
      );
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint(
        'HTTP ${err.requestOptions.method} ${err.requestOptions.path} '
        '→ ${err.response?.statusCode ?? err.type.name}',
      );
    }
    handler.next(err);
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(tokenStore: ref.watch(tokenStoreProvider));
});
