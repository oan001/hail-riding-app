import 'dart:io';

import 'package:dio/dio.dart';

import '../../utils/backoff.dart';
import '../api_client.dart';

/// Retries transient failures with exponential backoff. Non-idempotent
/// requests (POST) are only retried when they carry an Idempotency-Key, so a
/// retry can never create a second ride.
class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required Dio dio,
    this.maxRetries = 3,
    ExponentialBackoff? backoff,
    Future<void> Function(Duration)? delay,
  })  : _dio = dio,
        _backoff = backoff ?? ExponentialBackoff(),
        _delay = delay ?? Future<void>.delayed;

  static const _attemptKey = 'retryAttempt';
  static const _retryableStatuses = {500, 502, 503, 504};

  final Dio _dio;
  final int maxRetries;
  final ExponentialBackoff _backoff;
  final Future<void> Function(Duration) _delay;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final attempt = (options.extra[_attemptKey] as int?) ?? 0;

    if (attempt >= maxRetries || !_isTransient(err) || !_isSafe(options)) {
      return handler.next(err);
    }

    await _delay(_backoff.delayFor(attempt));
    options.extra[_attemptKey] = attempt + 1;
    try {
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  bool _isTransient(DioException err) => switch (err.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.connectionError =>
          true,
        DioExceptionType.badResponse =>
          _retryableStatuses.contains(err.response?.statusCode),
        DioExceptionType.unknown => err.error is SocketException,
        _ => false,
      };

  bool _isSafe(RequestOptions options) {
    const idempotentMethods = {'GET', 'HEAD', 'PUT', 'DELETE'};
    if (idempotentMethods.contains(options.method.toUpperCase())) return true;
    return options.headers.keys.any(
      (k) => k.toLowerCase() == ApiHeaders.idempotencyKey.toLowerCase(),
    );
  }
}
