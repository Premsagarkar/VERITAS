class AuthErrorMapper {
  static String mapErrorCode(String? code, [String? defaultMessage]) {
    if (code == null) {
      return defaultMessage ?? 'An unexpected authentication error occurred.';
    }

    switch (code) {
      case 'email-already-in-use':
        return 'This email address is already registered. Please sign in or reset your password.';
      case 'invalid-email':
        return 'The email address entered is not a valid email format.';
      case 'operation-not-allowed':
        return 'Email/Password sign-in is not enabled in Firebase. Please enable it in the Firebase Console under Authentication > Sign-in method.';
      case 'weak-password':
        return 'The password is too weak. Please use at least 8 characters with letters, numbers, and symbols.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact VERITAS support.';
      case 'user-not-found':
        return 'No account was found with this email address. Please sign up.';
      case 'wrong-password':
        return 'Incorrect password. Please double check and try again.';
      case 'invalid-credential':
        return 'Invalid email or password. Please check your credentials and try again.';
      case 'requires-recent-login':
        return 'This operation is sensitive and requires recent authentication. Please log in again.';
      case 'too-many-requests':
        return 'Too many unsuccessful attempts. Please wait a few moments before trying again.';
      case 'network-request-failed':
        return 'Unable to connect to authentication servers. Please check your internet connection.';
      case 'user-mismatch':
        return 'The provided credentials do not match the currently signed-in account.';
      case 'invalid-verification-code':
        return 'The verification code provided is invalid or has expired.';
      case 'invalid-verification-id':
        return 'The verification ID is invalid.';
      case 'expired-action-code':
        return 'This action link has expired. Please request a new link.';
      case 'invalid-action-code':
        return 'This action link is invalid or has already been used.';
      case 'missing-email':
        return 'Please enter your email address.';
      case 'missing-password':
        return 'Please enter your password.';
      case 'channel-error':
        return 'Please complete all required fields.';
      default:
        if (defaultMessage != null && defaultMessage.isNotEmpty) {
          return defaultMessage;
        }
        return 'Authentication failed ($code). Please try again.';
    }
  }
}
