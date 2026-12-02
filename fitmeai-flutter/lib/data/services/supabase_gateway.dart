import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/app_config.dart';

/// Holds active Supabase client state without hardcoding credentials.
class SupabaseGateway {
  SupabaseGateway._();

  static const _prefUrlKey = 'fitmeai_supabase_url';
  static const _prefAnonKey = 'fitmeai_supabase_anon_key';

  static bool _initialized = false;
  static String _activeUrl = '';

  static bool get isConfigured => _initialized;
  static String get activeUrl => _activeUrl;

  static SupabaseClient get client {
    if (!_initialized) {
      throw StateError(
        'Supabase is not configured. Provide SUPABASE_URL and SUPABASE_ANON_KEY.',
      );
    }
    return Supabase.instance.client;
  }

  static Future<bool> initializeFromEnvOrPrefs() async {
    if (_initialized) return true;

    var url = AppConfig.supabaseUrlFromEnv.trim();
    var anonKey = AppConfig.supabaseAnonKeyFromEnv.trim();

    if (url.isEmpty || anonKey.isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      url = (prefs.getString(_prefUrlKey) ?? '').trim();
      anonKey = (prefs.getString(_prefAnonKey) ?? '').trim();
    }

    if (url.isEmpty || anonKey.isEmpty) {
      return false;
    }

    return _initialize(url, anonKey);
  }

  static Future<bool> configureAndInitialize({
    required String url,
    required String anonKey,
  }) async {
    final trimmedUrl = url.trim();
    final trimmedKey = anonKey.trim();
    if (trimmedUrl.isEmpty || trimmedKey.isEmpty) {
      throw ArgumentError('Both Supabase URL and Anon Key are required.');
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUrlKey, trimmedUrl);
    await prefs.setString(_prefAnonKey, trimmedKey);

    if (_initialized) {
      return true;
    }
    return _initialize(trimmedUrl, trimmedKey);
  }

  static Future<void> clearSavedConfig() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUrlKey);
    await prefs.remove(_prefAnonKey);
  }

  static Future<bool> _initialize(String url, String anonKey) async {
    await Supabase.initialize(
      url: url,
      anonKey: anonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    _initialized = true;
    _activeUrl = url;
    return true;
  }
}
