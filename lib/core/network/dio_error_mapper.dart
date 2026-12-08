import 'dart:io';

import 'package:dio/dio.dart';

import '../errors/app_exception.dart';

AppException mapDioException(DioException e) {
  final error = e.error;
  if (error is AppException) return error;

  return switch (e.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.transformTimeout =>
      RequestTimeoutException(e.message ?? 'Timed out'),
    DioExceptionType.connectionError ||
    DioExceptionType.badCertificate =>
      NetworkException(e.message ?? 'Connection error'),
    DioExceptionType.cancel => const UnknownException('Request cancelled'),
    DioExceptionType.badResponse => _fromResponse(e.response),
    DioExceptionType.unknown => switch (error) {
        SocketException() => NetworkException(error.message),
        FormatException() => UnexpectedResponseException(error.message),
        _ => UnknownException(error?.toString() ?? 'Unknown error'),
      },
  };
}

AppException _fromResponse(Response<dynamic>? response) {
  final status = response?.statusCode ?? 0;
  var code = 'unknown';
  var message = 'Request failed with status $status';
  var details = const <String, dynamic>{};

  final body = response?.data;
  if (body is Map && body['error'] is Map) {
    final err = body['error'] as Map;
    if (err['code'] is String) code = err['code'] as String;
    if (err['message'] is String) message = err['message'] as String;
    if (err['details'] is Map) {
      details = Map<String, dynamic>.from(err['details'] as Map);
    }
  }

  return switch (status) {
    401 => UnauthorizedException(message),
    404 => NotFoundException(message),
    409 => ConflictException(code: code, message: message, details: details),
    400 || 422 => ValidationException(message),
    >= 500 => ServerException(status, message),
    _ => UnknownException(message),
  };
}
