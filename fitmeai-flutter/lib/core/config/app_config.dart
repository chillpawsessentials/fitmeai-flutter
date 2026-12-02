/// Build-time & runtime configuration for FitMeAI.
///
/// Public Supabase client credentials should be passed at build time via:
///   flutter build apk --release --dart-define-from-file=.env
/// or individual --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
///
/// NEVER embed service_role keys or AI/CV secret keys in the Flutter client.
class AppConfig {
  AppConfig._();

  static const String appName = 'FitMeAI';
  static const String headline =
      'Your Perfect Fit Starts Here — Shop Smarter, Return Less!';
  static const String applicationId = 'com.fitmeai.app';

  static const String supabaseUrlFromEnv = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );
  static const String supabaseAnonKeyFromEnv = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );
  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'production',
  );

  static const String passwordResetRedirectUrl =
      'com.fitmeai.app://reset-callback';
  static const String authCallbackRedirectUrl =
      'com.fitmeai.app://login-callback';

  static const int maxPhotoBytes = 10 * 1024 * 1024; // 10 MB
  static const int minPhotoWidthPx = 400;
  static const int minPhotoHeightPx = 600;
}
