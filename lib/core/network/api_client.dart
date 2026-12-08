import 'package:dio/dio.dart';

import '../errors/app_exception.dart';
import 'dio_error_mapper.dart';

abstract final class ApiHeaders {
  static const idempotencyKey = 'Idempotency-Key';
  static const authorization = 'Authorization';
}

abstract final class RequestFlags {
  static const skipAuth = 'skipAuth';
}

/// Thin wrapper over Dio: every response is a JSON object, every failure an
/// [AppException].
class ApiClient {
  ApiClient(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) =>
      _send(() => _dio.get<Object?>(path, queryParameters: query));

  Future<Map<String, dynamic>> post(
    String path, {
    Object? data,
    String? idempotencyKey,
    bool authenticated = true,
  }) =>
      _send(
        () => _dio.post<Object?>(
          path,
          data: data,
          options: Options(
            headers: {
              ApiHeaders.idempotencyKey: ?idempotencyKey,
            },
            extra: {RequestFlags.skipAuth: !authenticated},
          ),
        ),
      );

  Future<Map<String, dynamic>> _send(
    Future<Response<Object?>> Function() request,
  ) async {
    try {
      final response = await request();
      final body = response.data;
      if (body is Map) return Map<String, dynamic>.from(body);
      throw UnexpectedResponseException(
        'Expected a JSON object, got ${body.runtimeType}',
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}

/// Runs a response parser and turns shape errors into [UnexpectedResponseException].
T parseResponse<T>(T Function() parse) {
  try {
    return parse();
  } on FormatException catch (e) {
    throw UnexpectedResponseException(e.message);
  } on TypeError catch (e) {
    throw UnexpectedResponseException(e.toString());
  }
}
