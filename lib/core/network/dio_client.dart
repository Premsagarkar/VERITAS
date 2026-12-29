import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:veritas/core/constants/app_constants.dart';
import 'package:veritas/core/errors/exceptions.dart';

final dioClientProvider = Provider<DioClient>((ref) {
  return DioClient();
});

class DioClient {
  late final Dio dio;
  final FirebaseAuth? _auth;

  DioClient({String? baseUrl, FirebaseAuth? firebaseAuth, Dio? customDio})
      : _auth = firebaseAuth ?? _safeFirebaseAuth() {
    dio = customDio ??
        Dio(
          BaseOptions(
            baseUrl: baseUrl ?? AppConstants.baseUrl,
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 30),
            headers: {'Content-Type': 'application/json'},
          ),
        );

    dio.interceptors.add(
      QueuedInterceptorsWrapper(
        onRequest: (options, handler) async {
          final currentBase = AppConstants.baseUrl;
          if (currentBase.isEmpty && !options.path.startsWith('http')) {
            return handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.badResponse,
                error: 'API_BASE_URL is not configured for this release build.',
                message: 'API_BASE_URL is not configured. Rebuild with --dart-define=API_BASE_URL=https://... or set a Server URL in Settings.',
              ),
            );
          }
          options.baseUrl = currentBase;
          try {
            final user = _auth?.currentUser;
            if (user != null) {
              final token = await user.getIdToken();
              options.headers['Authorization'] = 'Bearer $token';
            } else {
              options.headers['Authorization'] = 'Bearer mock-token-user123';
            }
          } catch (e) {
            options.headers['Authorization'] = 'Bearer mock-token-user123';
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          // Handle 401 Unauthorized with token refresh and single retry
          if (error.response?.statusCode == 401) {
            try {
              final user = _auth?.currentUser;
              if (user != null) {
                final freshToken = await user.getIdToken(true);
                final retryOptions = error.requestOptions;
                retryOptions.headers['Authorization'] = 'Bearer $freshToken';
                final response = await dio.fetch(retryOptions);
                return handler.resolve(response);
              }
            } catch (_) {
              // Token refresh failed, continue to standard error mapping
            }
          }

          // Map DioException to strongly-typed AppException
          final appException = _mapDioErrorToAppException(error);
          return handler.reject(
            DioException(
              requestOptions: error.requestOptions,
              error: appException,
              response: error.response,
              type: error.type,
              message: appException.message,
            ),
          );
        },
      ),
    );
  }

  static FirebaseAuth? _safeFirebaseAuth() {
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  Future<bool> checkHealth() async {
    try {
      final res = await dio.get('/health');
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static AppException _mapDioErrorToAppException(DioException e) {
    final host = e.requestOptions.baseUrl;
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return NetworkException(
        'Request timed out while waiting for VERITAS server ($host). Please try again.',
      );
    }
    if (e.type == DioExceptionType.connectionError) {
      return NetworkException(
        'Cannot reach VERITAS server ($host). Check your Wi-Fi/internet or server status.',
      );
    }

    final response = e.response;
    if (response != null) {
      final statusCode = response.statusCode;
      final data = response.data;
      String message = 'An error occurred (${statusCode ?? "unknown"})';
      dynamic details;

      if (data is Map) {
        if (data['error'] is Map && data['error']['message'] != null) {
          message = data['error']['message'].toString();
          details = data['error']['details'];
        } else if (data['detail'] != null) {
          message = data['detail'].toString();
        } else if (data['message'] != null) {
          message = data['message'].toString();
        }
      }

      switch (statusCode) {
        case 401:
          return UnauthorizedException(message);
        case 403:
          return ForbiddenException(message);
        case 404:
          return NotFoundException(message);
        case 422:
          return ValidationException(message, details: details);
        case 429:
          return RateLimitException(message);
        default:
          return ServerException(message, statusCode);
      }
    }

    return NetworkException(e.message ?? 'Unknown connection failure');
  }
}
