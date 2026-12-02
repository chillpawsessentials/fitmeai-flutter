import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/app_config.dart';
import 'supabase_gateway.dart';

class AuthService {
  User? get currentUser =>
      SupabaseGateway.isConfigured ? SupabaseGateway.client.auth.currentUser : null;

  Session? get currentSession =>
      SupabaseGateway.isConfigured ? SupabaseGateway.client.auth.currentSession : null;

  Stream<AuthState> get onAuthStateChange => SupabaseGateway.isConfigured
      ? SupabaseGateway.client.auth.onAuthStateChange
      : const Stream.empty();

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {
    return SupabaseGateway.client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: AppConfig.authCallbackRedirectUrl,
      data: {'full_name': fullName.trim()},
    );
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return SupabaseGateway.client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await SupabaseGateway.client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: AppConfig.passwordResetRedirectUrl,
    );
  }

  Future<UserResponse> updatePassword(String newPassword) async {
    return SupabaseGateway.client.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  Future<void> signOut() async {
    if (SupabaseGateway.isConfigured) {
      await SupabaseGateway.client.auth.signOut();
    }
  }
}
