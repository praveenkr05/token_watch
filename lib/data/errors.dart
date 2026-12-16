/// Typed exception hierarchy for Token Watch data and provider layers.
sealed class AppException implements Exception {
  final String message;
  final String? userMessage;
  final Object? cause;

  const AppException(this.message, {this.userMessage, this.cause});

  String get displayMessage => userMessage ?? message;

  @override
  String toString() => '$runtimeType: $message';
}

class AuthError extends AppException {
  final int statusCode;
  const AuthError(this.statusCode, super.message,
      {super.userMessage, super.cause});

  @override
  String toString() => 'AuthError($statusCode): $message';
}

class AuthorizationError extends AppException {
  final int statusCode;
  const AuthorizationError(this.statusCode, super.message,
      {super.userMessage, super.cause});

  @override
  String toString() => 'AuthorizationError($statusCode): $message';
}

class RateLimitError extends AppException {
  final int statusCode;
  final Duration? retryAfter;
  const RateLimitError(this.statusCode, super.message,
      {this.retryAfter, super.userMessage, super.cause});

  @override
  String toString() =>
      'RateLimitError($statusCode, retryAfter=$retryAfter): $message';
}

class NetworkError extends AppException {
  const NetworkError(super.message, {super.userMessage, super.cause});
}

class TimeoutError extends AppException {
  const TimeoutError(super.message, {super.userMessage, super.cause});
}

class ServerError extends AppException {
  final int statusCode;
  const ServerError(this.statusCode, super.message,
      {super.userMessage, super.cause});

  @override
  String toString() => 'ServerError($statusCode): $message';
}

class ApiError extends AppException {
  final int statusCode;
  const ApiError(this.statusCode, super.message,
      {super.userMessage, super.cause});

  @override
  String toString() => 'ApiError($statusCode): $message';
}

class ParseError extends AppException {
  const ParseError(super.message, {super.userMessage, super.cause});
}

class UnsupportedFeatureError extends AppException {
  const UnsupportedFeatureError(super.message,
      {super.userMessage, super.cause});
}

class ConfigurationError extends AppException {
  const ConfigurationError(super.message, {super.userMessage, super.cause});
}

class StorageError extends AppException {
  const StorageError(super.message, {super.userMessage, super.cause});
}
