import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/utils/image_validator.dart';
import '../models/body_photo.dart';
import 'supabase_gateway.dart';

class PhotoStorageService {
  static const String bucketName = 'body-photos';

  Future<List<BodyPhoto>> fetchUserPhotos(String userId) async {
    final client = SupabaseGateway.client;
    final rows = await client
        .from('body_photos')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    final photos = <BodyPhoto>[];
    for (final row in (rows as List<dynamic>).cast<Map<String, dynamic>>()) {
      final path = row['storage_path'] as String;
      String? signedUrl;
      try {
        signedUrl = await client.storage.from(bucketName).createSignedUrl(path, 900);
      } catch (_) {
        signedUrl = null;
      }
      photos.add(BodyPhoto.fromJson(row, signedPreviewUrl: signedUrl));
    }
    return photos;
  }

  Future<BodyPhoto> uploadOrReplacePhoto({
    required String userId,
    required BodyPhotoType photoType,
    required Uint8List bytes,
    required String fileName,
    required DateTime consentGrantedAt,
  }) async {
    final validation = ImageValidator.validateBytes(bytes, fileName: fileName);
    if (!validation.isValid) {
      throw ArgumentError(validation.errorMessage ?? 'Invalid photo file.');
    }

    final mime = validation.mimeType!;
    final ext = switch (mime) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'jpg',
    };

    final client = SupabaseGateway.client;
    final objectPath = '$userId/${photoType.name}.$ext';

    // Remove older file with different extension if present
    final existing = await client
        .from('body_photos')
        .select('storage_path')
        .eq('user_id', userId)
        .eq('photo_type', photoType.name)
        .maybeSingle();

    if (existing != null) {
      final oldPath = existing['storage_path'] as String?;
      if (oldPath != null && oldPath != objectPath) {
        await client.storage.from(bucketName).remove([oldPath]);
      }
    }

    await client.storage.from(bucketName).uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(
            contentType: mime,
            upsert: true,
          ),
        );

    final row = await client
        .from('body_photos')
        .upsert(
          {
            'user_id': userId,
            'photo_type': photoType.name,
            'storage_path': objectPath,
            'mime_type': mime,
            'file_size_bytes': bytes.length,
            'image_width': validation.width,
            'image_height': validation.height,
            'consent_granted_at': consentGrantedAt.toUtc().toIso8601String(),
            'validation_status': 'validated',
            'quality_notes': validation.warningMessage,
          },
          onConflict: 'user_id,photo_type',
        )
        .select()
        .single();

    final signedUrl =
        await client.storage.from(bucketName).createSignedUrl(objectPath, 900);
    return BodyPhoto.fromJson(row, signedPreviewUrl: signedUrl);
  }

  Future<void> deletePhoto({
    required String userId,
    required BodyPhoto photo,
  }) async {
    final client = SupabaseGateway.client;
    await client.storage.from(bucketName).remove([photo.storagePath]);
    await client
        .from('body_photos')
        .delete()
        .eq('id', photo.id)
        .eq('user_id', userId);
  }
}
