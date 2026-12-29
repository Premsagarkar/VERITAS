import 'package:veritas/core/errors/exceptions.dart';

abstract class Failure {
  final String message;
  final int? statusCode;

  const Failure(this.message, [this.statusCode]);

  @override
  String toString() => '$runtimeType: $message';
}

class ServerFailure extends Failure {
  const ServerFailure([super.message = 'Server error occurred.', super.statusCode]);
}

class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'Please check your internet connection.']);
}

class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

class NotFoundFailure extends Failure {
  const NotFoundFailure([String message = 'Resource not found.']) : super(message, 404);
}

class ValidationFailure extends Failure {
  const ValidationFailure(String message) : super(message, 422);
}

class RateLimitFailure extends Failure {
  const RateLimitFailure([String message = 'Too many requests. Please slow down.'])
      : super(message, 429);
}

Failure mapExceptionToFailure(Object e) {
  if (e is AppException) {
    if (e is NetworkException) return NetworkFailure(e.message);
    if (e is UnauthorizedException || e is ForbiddenException) return AuthFailure(e.message);
    if (e is NotFoundException) return NotFoundFailure(e.message);
    if (e is ValidationException) return ValidationFailure(e.message);
    if (e is RateLimitException) return RateLimitFailure(e.message);
    return ServerFailure(e.message, e.statusCode);
  }
  return ServerFailure(e.toString());
}
