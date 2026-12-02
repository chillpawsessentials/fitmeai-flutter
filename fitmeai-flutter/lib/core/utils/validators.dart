/// Input validation helpers for authentication, body profile, and product URLs.
class Validators {
  Validators._();

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );

  static String? validateEmail(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Email address is required.';
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) {
      return 'Password is required.';
    }
    if (v.length < 8) {
      return 'Password must be at least 8 characters.';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'[0-9]').hasMatch(v)) {
      return 'Include at least one letter and one number.';
    }
    return null;
  }

  static String? validateConfirmPassword(String? value, String password) {
    if ((value ?? '') != password) {
      return 'Passwords do not match.';
    }
    return null;
  }

  static String? validateProductUrl(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Please paste a clothing product URL.';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      return 'Enter a complete URL starting with https:// or http://';
    }
    if (uri.scheme != 'https' && uri.scheme != 'http') {
      return 'Only http:// and https:// URLs are supported.';
    }
    final host = uri.host.toLowerCase();
    if (host == 'localhost' ||
        host == '127.0.0.1' ||
        host.startsWith('192.168.') ||
        host.startsWith('10.')) {
      return 'Please enter a public retail product URL.';
    }
    return null;
  }

  static String? validateHeightCm(double? cm) {
    if (cm == null) {
      return 'Height is required.';
    }
    if (cm < 120 || cm > 220) {
      return 'Please enter a realistic adult height (3\'11" – 7\'2" / 120 – 220 cm).';
    }
    return null;
  }

  static String? validateOptionalWeightKg(double? kg) {
    if (kg == null) return null;
    if (kg < 32 || kg > 230) {
      return 'Weight must be between 70 lbs (32 kg) and 507 lbs (230 kg).';
    }
    return null;
  }

  static String? validateMeasurementCm(
    double? valueCm, {
    required String label,
    double minCm = 40,
    double maxCm = 190,
  }) {
    if (valueCm == null) return null;
    if (valueCm < minCm || valueCm > maxCm) {
      return '$label is outside expected bounds ($minCm–$maxCm cm).';
    }
    return null;
  }
}
