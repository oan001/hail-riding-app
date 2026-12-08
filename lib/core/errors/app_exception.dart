sealed class AppException implements Exception {
  const AppException(this.message);

  final String message;

  String get userMessage;

  bool get isRetryable => false;

  @override
  String toString() => '$runtimeType: $message';
}

final class NetworkException extends AppException {
  const NetworkException([super.message = 'No internet connection']);

  @override
  String get userMessage =>
      "You're offline. Check your connection and try again.";

  @override
  bool get isRetryable => true;
}

final class RequestTimeoutException extends AppException {
  const RequestTimeoutException([super.message = 'Request timed out']);

  @override
  String get userMessage => 'The server is taking too long to respond.';

  @override
  bool get isRetryable => true;
}

final class ServerException extends AppException {
  const ServerException(this.statusCode, [super.message = 'Server error']);

  final int statusCode;

  @override
  String get userMessage =>
      'Something went wrong on our side. Please try again.';

  @override
  bool get isRetryable => true;
}

final class UnauthorizedException extends AppException {
  const UnauthorizedException([super.message = 'Unauthorized']);

  @override
  String get userMessage => 'Your session expired. Please try again.';

  @override
  bool get isRetryable => true;
}

final class NotFoundException extends AppException {
  const NotFoundException([super.message = 'Not found']);

  @override
  String get userMessage => "We couldn't find what you were looking for.";
}

final class ConflictException extends AppException {
  const ConflictException({
    required this.code,
    required String message,
    this.details = const {},
  }) : super(message);

  final String code;
  final Map<String, dynamic> details;

  @override
  String get userMessage => message;
}

final class ValidationException extends AppException {
  const ValidationException(super.message);

  @override
  String get userMessage => message;
}

final class UnexpectedResponseException extends AppException {
  const UnexpectedResponseException(super.message);

  @override
  String get userMessage =>
      'We received an unexpected response. Please try again.';

  @override
  bool get isRetryable => true;
}

final class UnknownException extends AppException {
  const UnknownException(super.message);

  @override
  String get userMessage => 'Something went wrong. Please try again.';

  @override
  bool get isRetryable => true;
}
