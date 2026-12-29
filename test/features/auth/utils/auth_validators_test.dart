import 'package:flutter_test/flutter_test.dart';
import 'package:veritas/features/auth/utils/auth_validators.dart';

void main() {
  group('AuthValidators Tests', () {
    group('validateName', () {
      test('returns error for null or empty name', () {
        expect(AuthValidators.validateName(null), equals('Name is required'));
        expect(AuthValidators.validateName(''), equals('Name is required'));
        expect(AuthValidators.validateName('   '), equals('Name is required'));
      });

      test('returns error for name shorter than 2 characters', () {
        expect(AuthValidators.validateName('A'), equals('Name must be at least 2 characters'));
      });

      test('returns null for valid names', () {
        expect(AuthValidators.validateName('Jane Doe'), isNull);
        expect(AuthValidators.validateName('Al'), isNull);
      });
    });

    group('validateEmail', () {
      test('returns error for null or empty email', () {
        expect(AuthValidators.validateEmail(null), equals('Email address is required'));
        expect(AuthValidators.validateEmail(''), equals('Email address is required'));
        expect(AuthValidators.validateEmail('   '), equals('Email address is required'));
      });

      test('returns error for invalid email formats', () {
        expect(AuthValidators.validateEmail('plainaddress'), equals('Please enter a valid email address'));
        expect(AuthValidators.validateEmail('missingat.com'), equals('Please enter a valid email address'));
        expect(AuthValidators.validateEmail('@missingusername.com'), equals('Please enter a valid email address'));
        expect(AuthValidators.validateEmail('user@nodomain'), equals('Please enter a valid email address'));
      });

      test('returns null for valid emails', () {
        expect(AuthValidators.validateEmail('user@example.com'), isNull);
        expect(AuthValidators.validateEmail('test.user+tag@domain.co.uk'), isNull);
        expect(AuthValidators.validateEmail('jane_doe@veritas.ai'), isNull);
      });
    });

    group('validatePassword', () {
      test('returns error for null or empty password', () {
        expect(AuthValidators.validatePassword(null), equals('Password is required'));
        expect(AuthValidators.validatePassword(''), equals('Password is required'));
      });

      test('returns error for password shorter than 8 characters', () {
        expect(AuthValidators.validatePassword('Aa1!'), equals('Password must be at least 8 characters'));
      });

      test('returns error for password missing uppercase letter', () {
        expect(AuthValidators.validatePassword('password123!'),
            equals('Password must contain at least one uppercase letter'));
      });

      test('returns error for password missing lowercase letter', () {
        expect(AuthValidators.validatePassword('PASSWORD123!'),
            equals('Password must contain at least one lowercase letter'));
      });

      test('returns error for password missing number', () {
        expect(AuthValidators.validatePassword('Password!'),
            equals('Password must contain at least one number'));
      });

      test('returns error for password missing special character', () {
        expect(AuthValidators.validatePassword('Password123'),
            equals('Password must contain at least one special character'));
      });

      test('returns null for valid strong password', () {
        expect(AuthValidators.validatePassword('Veritas#2026'), isNull);
        expect(AuthValidators.validatePassword('SecurePass123!'), isNull);
      });
    });

    group('validateConfirmPassword', () {
      test('returns error for null or empty confirm password', () {
        expect(AuthValidators.validateConfirmPassword(null, 'Veritas#2026'),
            equals('Please confirm your password'));
        expect(AuthValidators.validateConfirmPassword('', 'Veritas#2026'),
            equals('Please confirm your password'));
      });

      test('returns error when passwords do not match', () {
        expect(AuthValidators.validateConfirmPassword('WrongPass123!', 'Veritas#2026'),
            equals('Passwords do not match'));
      });

      test('returns null when passwords match', () {
        expect(AuthValidators.validateConfirmPassword('Veritas#2026', 'Veritas#2026'), isNull);
      });
    });
  });
}
