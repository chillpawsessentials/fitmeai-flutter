class BodyMeasurement {
  const BodyMeasurement({
    this.id,
    required this.userId,
    this.bustCm,
    this.waistCm,
    this.hipsCm,
    this.shoulderWidthCm,
    this.inseamCm,
    this.heightCm,
    this.weightKg,
    this.measurementSource = 'manual',
    this.modelProvider,
    this.uncertaintyNotes = const {},
    this.isVerifiedByUser = false,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  final String? id;
  final String userId;
  final double? bustCm;
  final double? waistCm;
  final double? hipsCm;
  final double? shoulderWidthCm;
  final double? inseamCm;
  final double? heightCm;
  final double? weightKg;
  final String measurementSource; // 'manual' | 'cv_model' | 'hybrid'
  final String? modelProvider;
  final Map<String, dynamic> uncertaintyNotes;
  final bool isVerifiedByUser;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get hasCoreMeasurements =>
      bustCm != null || waistCm != null || hipsCm != null;

  bool get hasCompleteDressMeasurements =>
      bustCm != null && waistCm != null && hipsCm != null;

  factory BodyMeasurement.fromJson(Map<String, dynamic> json) {
    return BodyMeasurement(
      id: json['id'] as String?,
      userId: json['user_id'] as String,
      bustCm: (json['bust_cm'] as num?)?.toDouble(),
      waistCm: (json['waist_cm'] as num?)?.toDouble(),
      hipsCm: (json['hips_cm'] as num?)?.toDouble(),
      shoulderWidthCm: (json['shoulder_width_cm'] as num?)?.toDouble(),
      inseamCm: (json['inseam_cm'] as num?)?.toDouble(),
      heightCm: (json['height_cm'] as num?)?.toDouble(),
      weightKg: (json['weight_kg'] as num?)?.toDouble(),
      measurementSource: (json['measurement_source'] as String?) ?? 'manual',
      modelProvider: json['model_provider'] as String?,
      uncertaintyNotes:
          (json['uncertainty_notes'] as Map<String, dynamic>?) ?? const {},
      isVerifiedByUser: (json['is_verified_by_user'] as bool?) ?? false,
      isActive: (json['is_active'] as bool?) ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toInsertJson() => {
        'user_id': userId,
        'bust_cm': bustCm,
        'waist_cm': waistCm,
        'hips_cm': hipsCm,
        'shoulder_width_cm': shoulderWidthCm,
        'inseam_cm': inseamCm,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'measurement_source': measurementSource,
        'model_provider': modelProvider,
        'uncertainty_notes': uncertaintyNotes,
        'is_verified_by_user': isVerifiedByUser,
        'is_active': isActive,
      };
}
