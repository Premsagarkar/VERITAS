abstract class AppException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic details;

  AppException(this.message, {this.statusCode, this.details});

  @override
  String toString() => statusCode != null ? '$message (HTTP $statusCode)' : message;
}

class NetworkException extends AppException {
  NetworkException([super.message = 'Network connection error. Please check your internet connection.']);
}

class UnauthorizedException extends AppException {
  UnauthorizedException([super.message = 'Authentication required or session expired. Please sign in again.'])
      : super(statusCode: 401);
}

class ForbiddenException extends AppException {
  ForbiddenException([super.message = 'Access denied for this resource.'])
      : super(statusCode: 403);
}

class NotFoundException extends AppException {
  NotFoundException([super.message = 'The requested resource was not found.'])
      : super(statusCode: 404);
}

class ValidationException extends AppException {
  ValidationException(super.message, {super.details})
      : super(statusCode: 422);
}

class RateLimitException extends AppException {
  RateLimitException([super.message = 'Rate limit exceeded. Please wait a moment before trying again.'])
      : super(statusCode: 429);
}

class ServerException extends AppException {
  ServerException([super.message = 'An unexpected server error occurred.', int? statusCode])
      : super(statusCode: statusCode ?? 500);
}

class CacheException extends AppException {
  CacheException([super.message = 'Cache operation failed.']);
}

class AuthException extends AppException {
  final String? code;
  AuthException(super.message, [this.code]) : super(details: code);

  @override
  String toString() => code != null ? '$message ($code)' : message;
}
