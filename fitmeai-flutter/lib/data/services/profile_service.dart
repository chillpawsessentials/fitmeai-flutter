import '../models/body_measurement.dart';
import '../models/user_profile.dart';
import 'supabase_gateway.dart';

class ProfileService {
  Future<UserProfile?> fetchProfile(String userId) async {
    final res = await SupabaseGateway.client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();

    if (res == null) return null;
    return UserProfile.fromJson(res);
  }

  Future<UserProfile> upsertProfile(UserProfile profile) async {
    final res = await SupabaseGateway.client
        .from('profiles')
        .upsert(profile.toJson())
        .select()
        .single();
    return UserProfile.fromJson(res);
  }

  Future<UserProfile> grantPhotoConsent(String userId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final res = await SupabaseGateway.client
        .from('profiles')
        .update({
          'photo_consent_granted': true,
          'photo_consent_granted_at': now,
        })
        .eq('id', userId)
        .select()
        .single();
    return UserProfile.fromJson(res);
  }

  Future<BodyMeasurement?> fetchActiveMeasurement(String userId) async {
    final res = await SupabaseGateway.client
        .from('body_measurements')
        .select()
        .eq('user_id', userId)
        .eq('is_active', true)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (res == null) return null;
    return BodyMeasurement.fromJson(res);
  }

  Future<BodyMeasurement> saveMeasurements(BodyMeasurement measurement) async {
    final client = SupabaseGateway.client;
    await client
        .from('body_measurements')
        .update({'is_active': false})
        .eq('user_id', measurement.userId)
        .eq('is_active', true);

    final res = await client
        .from('body_measurements')
        .insert(measurement.toInsertJson())
        .select()
        .single();

    return BodyMeasurement.fromJson(res);
  }
}
