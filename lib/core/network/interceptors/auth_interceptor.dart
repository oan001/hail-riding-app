import 'package:dio/dio.dart';

import '../api_client.dart';

/// Adds the bearer token and, on a 401, refreshes the session once and
/// replays the request. Concurrent 401s share a single refresh.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required Dio dio,
    required Future<String?> Function() readToken,
    required Future<String?> Function() refreshToken,
  })  : _dio = dio,
        _readToken = readToken,
        _refreshToken = refreshToken;

  static const _retriedKey = 'authRetried';

  final Dio _dio;
  final Future<String?> Function() _readToken;
  final Future<String?> Function() _refreshToken;
  Future<String?>? _refreshing;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[RequestFlags.skipAuth] != true) {
      final token = await _readToken();
      if (token != null) {
        options.headers[ApiHeaders.authorization] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final shouldRefresh = err.response?.statusCode == 401 &&
        options.extra[RequestFlags.skipAuth] != true &&
        options.extra[_retriedKey] != true;
    if (!shouldRefresh) return handler.next(err);

    final String? token;
    try {
      token = await (_refreshing ??=
          _refreshToken().whenComplete(() => _refreshing = null));
    } catch (_) {
      return handler.next(err);
    }
    if (token == null) return handler.next(err);

    options.extra[_retriedKey] = true;
    options.headers[ApiHeaders.authorization] = 'Bearer $token';
    try {
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
