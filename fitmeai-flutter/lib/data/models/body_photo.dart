enum BodyPhotoType { front, side }

class BodyPhoto {
  const BodyPhoto({
    required this.id,
    required this.userId,
    required this.photoType,
    required this.storagePath,
    required this.mimeType,
    required this.fileSizeBytes,
    this.imageWidth,
    this.imageHeight,
    required this.consentGrantedAt,
    this.signedPreviewUrl,
    this.localFilePath,
    this.qualityNotes,
    this.createdAt,
  });

  final String id;
  final String userId;
  final BodyPhotoType photoType;
  final String storagePath;
  final String mimeType;
  final int fileSizeBytes;
  final int? imageWidth;
  final int? imageHeight;
  final DateTime consentGrantedAt;
  final String? signedPreviewUrl;
  final String? localFilePath;
  final String? qualityNotes;
  final DateTime? createdAt;

  factory BodyPhoto.fromJson(
    Map<String, dynamic> json, {
    String? signedPreviewUrl,
  }) {
    return BodyPhoto(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      photoType: (json['photo_type'] as String) == 'side'
          ? BodyPhotoType.side
          : BodyPhotoType.front,
      storagePath: json['storage_path'] as String,
      mimeType: json['mime_type'] as String,
      fileSizeBytes: (json['file_size_bytes'] as num).toInt(),
      imageWidth: (json['image_width'] as num?)?.toInt(),
      imageHeight: (json['image_height'] as num?)?.toInt(),
      consentGrantedAt: DateTime.parse(json['consent_granted_at'] as String),
      signedPreviewUrl: signedPreviewUrl,
      qualityNotes: json['quality_notes'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }
}
