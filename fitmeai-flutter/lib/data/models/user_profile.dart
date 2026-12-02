class UserProfile {
  const UserProfile({
    required this.id,
    this.email,
    this.fullName,
    this.preferredUnitSystem = 'us',
    this.heightCm,
    this.weightKg,
    this.photoConsentGranted = false,
    this.photoConsentGrantedAt,
    this.onboardingCompleted = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String? email;
  final String? fullName;
  final String preferredUnitSystem; // 'us' | 'metric'
  final double? heightCm;
  final double? weightKg;
  final bool photoConsentGranted;
  final DateTime? photoConsentGrantedAt;
  final bool onboardingCompleted;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get useUsUnits => preferredUnitSystem != 'metric';

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      email: json['email'] as String?,
      fullName: json['full_name'] as String?,
      preferredUnitSystem:
          (json['preferred_unit_system'] as String?) ?? 'us',
      heightCm: (json['height_cm'] as num?)?.toDouble(),
      weightKg: (json['weight_kg'] as num?)?.toDouble(),
      photoConsentGranted: (json['photo_consent_granted'] as bool?) ?? false,
      photoConsentGrantedAt: json['photo_consent_granted_at'] != null
          ? DateTime.tryParse(json['photo_consent_granted_at'] as String)
          : null,
      onboardingCompleted: (json['onboarding_completed'] as bool?) ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'full_name': fullName,
        'preferred_unit_system': preferredUnitSystem,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'photo_consent_granted': photoConsentGranted,
        'photo_consent_granted_at': photoConsentGrantedAt?.toIso8601String(),
        'onboarding_completed': onboardingCompleted,
      };

  UserProfile copyWith({
    String? fullName,
    String? preferredUnitSystem,
    double? heightCm,
    double? weightKg,
    bool clearWeight = false,
    bool? photoConsentGranted,
    DateTime? photoConsentGrantedAt,
    bool? onboardingCompleted,
  }) {
    return UserProfile(
      id: id,
      email: email,
      fullName: fullName ?? this.fullName,
      preferredUnitSystem: preferredUnitSystem ?? this.preferredUnitSystem,
      heightCm: heightCm ?? this.heightCm,
      weightKg: clearWeight ? null : (weightKg ?? this.weightKg),
      photoConsentGranted: photoConsentGranted ?? this.photoConsentGranted,
      photoConsentGrantedAt:
          photoConsentGrantedAt ?? this.photoConsentGrantedAt,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
