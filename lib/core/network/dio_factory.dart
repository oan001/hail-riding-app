import 'package:dio/dio.dart';

import '../config/app_config.dart';
import 'interceptors/auth_interceptor.dart';
import 'interceptors/retry_interceptor.dart';

Dio createDio({
  required AppConfig config,
  required Future<String?> Function() readToken,
  required Future<String?> Function() refreshToken,
  HttpClientAdapter? adapter,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl,
      connectTimeout: config.connectTimeout,
      receiveTimeout: config.receiveTimeout,
      sendTimeout: config.connectTimeout,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    ),
  );
  if (adapter != null) dio.httpClientAdapter = adapter;
  dio.interceptors.addAll([
    AuthInterceptor(
      dio: dio,
      readToken: readToken,
      refreshToken: refreshToken,
    ),
    RetryInterceptor(dio: dio, maxRetries: config.maxRetries),
  ]);
  return dio;
}
