import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/features/auth/utils/auth_error_mapper.dart';

void main() {
  group('AuthErrorMapper Tests', () {
    test('maps email-already-in-use to friendly message', () {
      final msg = AuthErrorMapper.mapErrorCode('email-already-in-use');
      expect(msg, contains('already registered'));
    });

    test('maps invalid-email to friendly message', () {
      final msg = AuthErrorMapper.mapErrorCode('invalid-email');
      expect(msg, contains('not a valid email format'));
    });

    test('maps weak-password to friendly message', () {
      final msg = AuthErrorMapper.mapErrorCode('weak-password');
      expect(msg, contains('too weak'));
    });

    test('maps user-disabled to friendly message', () {
      final msg = AuthErrorMapper.mapErrorCode('user-disabled');
      expect(msg, contains('account has been disabled'));
    });

    test('maps user-not-found to friendly message', () {
      final msg = AuthErrorMapper.mapErrorCode('user-not-found');
      expect(msg, contains('No account was found'));
    });

    test('maps wrong-password to friendly message', () {
      final msg = AuthErrorMapper.mapErrorCode('wrong-password');
      expect(msg, contains('Incorrect password'));
    });

    test('maps invalid-credential to friendly message', () {
      final msg = AuthErrorMapper.mapErrorCode('invalid-credential');
      expect(msg, contains('Invalid email or password'));
    });

    test('maps requires-recent-login to friendly message', () {
      final msg = AuthErrorMapper.mapErrorCode('requires-recent-login');
      expect(msg, contains('recent authentication'));
    });

    test('maps too-many-requests to friendly message', () {
      final msg = AuthErrorMapper.mapErrorCode('too-many-requests');
      expect(msg, contains('Too many unsuccessful attempts'));
    });

    test('maps network-request-failed to friendly message', () {
      final msg = AuthErrorMapper.mapErrorCode('network-request-failed');
      expect(msg, contains('internet connection'));
    });

    test('returns default message or fallback for unknown code', () {
      expect(
        AuthErrorMapper.mapErrorCode('unknown-error-code', 'Custom message'),
        equals('Custom message'),
      );
      expect(
        AuthErrorMapper.mapErrorCode('unknown-code'),
        contains('Authentication failed (unknown-code)'),
      );
      expect(
        AuthErrorMapper.mapErrorCode(null),
        equals('An unexpected authentication error occurred.'),
      );
    });
  });
}
