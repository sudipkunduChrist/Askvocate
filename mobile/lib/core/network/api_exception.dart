enum ApiErrorType {
  network,
  timeout,
  badRequest,
  unauthorized,
  forbidden,
  notFound,
  server,
  cancelled,
  unknown,
}

/// Friendly, user-displayable error produced by [ApiClient].
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.type = ApiErrorType.unknown,
    this.statusCode,
  });

  final String message;
  final ApiErrorType type;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401 || type == ApiErrorType.unauthorized;
  bool get isNetworkError =>
      type == ApiErrorType.network || type == ApiErrorType.timeout;

  @override
  String toString() => 'ApiException($statusCode, $type): $message';
}
