class AuthValidators {
  static String? validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Name is required';
    }
    if (value.trim().length < 2) {
      return 'Name must be at least 2 characters';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email address is required';
    }
    final email = value.trim();
    // Standard RFC-compliant email regex
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9.!#$%&’*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$',
    );
    if (!emailRegex.hasMatch(email)) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }
    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return 'Password must contain at least one uppercase letter';
    }
    if (!RegExp(r'[a-z]').hasMatch(value)) {
      return 'Password must contain at least one lowercase letter';
    }
    if (!RegExp(r'[0-9]').hasMatch(value)) {
      return 'Password must contain at least one number';
    }
    if (!RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(value)) {
      return 'Password must contain at least one special character';
    }
    return null;
  }

  static String? validateConfirmPassword(String? value, String? password) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }
    if (value != password) {
      return 'Passwords do not match';
    }
    return null;
  }

  static String? suggestEmailTypo(String email) {
    final trimmed = email.trim();
    if (!trimmed.contains('@')) return null;
    final parts = trimmed.split('@');
    if (parts.length != 2) return null;
    final user = parts[0];
    final domain = parts[1].toLowerCase();

    const typos = {
      'gmai.com': 'gmail.com',
      'gamil.com': 'gmail.com',
      'gmial.com': 'gmail.com',
      'gmaill.com': 'gmail.com',
      'gnail.com': 'gmail.com',
      'yaho.com': 'yahoo.com',
      'yahooo.com': 'yahoo.com',
      'hotmial.com': 'hotmail.com',
      'hotmai.com': 'hotmail.com',
      'outlok.com': 'outlook.com',
      'outloo.com': 'outlook.com',
      'iclud.com': 'icloud.com',
    };

    if (typos.containsKey(domain)) {
      return '$user@${typos[domain]}';
    }
    return null;
  }

  static String friendlyErrorMessage(String? raw) {
    if (raw == null || raw.isEmpty) return 'An unexpected error occurred.';
    final lower = raw.toLowerCase();
    if (lower.contains('api-key-not-valid') || lower.contains('api key not valid')) {
      return "This app isn't connected to Firebase correctly.";
    }
    if (lower.contains('user-not-found')) {
      return "No account found with this email.";
    }
    if (lower.contains('wrong-password') || lower.contains('invalid-credential')) {
      return "Invalid email or password.";
    }
    if (lower.contains('email-already-in-use')) {
      return "This email address is already registered.";
    }
    if (lower.contains('invalid-email')) {
      return "Please enter a valid email address.";
    }
    if (lower.contains('network-request-failed')) {
      return "A network error occurred. Please check your connection.";
    }
    if (lower.contains('too-many-requests')) {
      return "Too many attempts. Please try again later.";
    }
    return raw;
  }
}
