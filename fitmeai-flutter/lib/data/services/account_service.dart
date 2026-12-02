import 'supabase_gateway.dart';

class AccountService {
  /// Deletes all user photos, profile, measurements, products, recommendations,
  /// history, and the auth user record via the server-side `delete-account` Edge Function.
  Future<void> deleteAccountAndData(String userId) async {
    final client = SupabaseGateway.client;
    final res = await client.functions.invoke('delete-account', body: const {});

    final data = res.data is Map<String, dynamic>
        ? res.data as Map<String, dynamic>
        : <String, dynamic>{};

    if (data['deleted'] != true) {
      throw Exception(
        (data['error'] as String?) ??
            'Account deletion requires the delete-account Supabase Edge Function to be deployed.',
      );
    }

    await client.auth.signOut();
  }
}
