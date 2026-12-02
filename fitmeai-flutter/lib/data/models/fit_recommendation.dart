class MeasurementComparison {
  const MeasurementComparison({
    required this.metric,
    required this.userCm,
    this.chartMinCm,
    this.chartMaxCm,
    required this.diffFromMidCm,
    required this.status,
  });

  final String metric;
  final double userCm;
  final double? chartMinCm;
  final double? chartMaxCm;
  final double diffFromMidCm;
  final String status; // 'ideal' | 'snug' | 'too_tight' | 'relaxed' | 'too_loose'

  factory MeasurementComparison.fromJson(Map<String, dynamic> json) {
    return MeasurementComparison(
      metric: (json['metric'] as String?) ?? '',
      userCm: (json['user_cm'] as num?)?.toDouble() ?? 0,
      chartMinCm: (json['chart_min_cm'] as num?)?.toDouble(),
      chartMaxCm: (json['chart_max_cm'] as num?)?.toDouble(),
      diffFromMidCm: (json['diff_from_mid_cm'] as num?)?.toDouble() ?? 0,
      status: (json['status'] as String?) ?? 'ideal',
    );
  }

  Map<String, dynamic> toJson() => {
        'metric': metric,
        'user_cm': userCm,
        'chart_min_cm': chartMinCm,
        'chart_max_cm': chartMaxCm,
        'diff_from_mid_cm': diffFromMidCm,
        'status': status,
      };
}

class SizeEvaluation {
  const SizeEvaluation({
    required this.sizeLabel,
    required this.score,
    required this.fitFeel,
    required this.comparisons,
  });

  final String sizeLabel;
  final double score;
  final String fitFeel;
  final List<MeasurementComparison> comparisons;

  factory SizeEvaluation.fromJson(Map<String, dynamic> json) {
    return SizeEvaluation(
      sizeLabel: (json['size_label'] as String?) ?? '',
      score: (json['score'] as num?)?.toDouble() ?? 0,
      fitFeel: (json['fit_feel'] as String?) ?? 'regular',
      comparisons: (json['comparisons'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(MeasurementComparison.fromJson)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'size_label': sizeLabel,
        'score': score,
        'fit_feel': fitFeel,
        'comparisons': comparisons.map((c) => c.toJson()).toList(),
      };
}

class FitRecommendation {
  const FitRecommendation({
    this.id,
    required this.userId,
    required this.productId,
    this.measurementId,
    this.recommendedSize,
    this.alternativeSize,
    required this.fitFeel,
    this.compatibilityScore,
    required this.confidenceLevel,
    required this.reasoning,
    this.sizeEvaluations = const [],
    this.measurementComparison = const [],
    this.missingInformation = const [],
    this.disclaimer =
        'Fit recommendations are data-driven estimates based on available measurements and product details. A perfect fit is not guaranteed.',
    this.createdAt,
  });

  final String? id;
  final String userId;
  final String productId;
  final String? measurementId;
  final String? recommendedSize;
  final String? alternativeSize;
  final String fitFeel; // 'tight' | 'regular' | 'relaxed' | 'unknown'
  final double? compatibilityScore;
  final String confidenceLevel; // 'high' | 'medium' | 'low' | 'insufficient'
  final String reasoning;
  final List<SizeEvaluation> sizeEvaluations;
  final List<MeasurementComparison> measurementComparison;
  final List<String> missingInformation;
  final String disclaimer;
  final DateTime? createdAt;

  bool get isInsufficient => confidenceLevel == 'insufficient' || recommendedSize == null;

  factory FitRecommendation.fromJson(Map<String, dynamic> json) {
    return FitRecommendation(
      id: json['id'] as String?,
      userId: (json['user_id'] as String?) ?? '',
      productId: (json['product_id'] as String?) ?? '',
      measurementId: json['measurement_id'] as String?,
      recommendedSize: json['recommended_size'] as String?,
      alternativeSize: json['alternative_size'] as String?,
      fitFeel: (json['fit_feel'] as String?) ?? 'unknown',
      compatibilityScore: (json['compatibility_score'] as num?)?.toDouble(),
      confidenceLevel: (json['confidence_level'] as String?) ?? 'insufficient',
      reasoning: (json['reasoning'] as String?) ?? '',
      sizeEvaluations: (json['size_evaluations'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(SizeEvaluation.fromJson)
          .toList(),
      measurementComparison:
          (json['measurement_comparison'] as List<dynamic>? ?? [])
              .whereType<Map<String, dynamic>>()
              .map(MeasurementComparison.fromJson)
              .toList(),
      missingInformation:
          (json['missing_information'] as List<dynamic>? ?? [])
              .map((e) => e.toString())
              .toList(),
      disclaimer: (json['disclaimer'] as String?) ??
          'Fit recommendations are data-driven estimates based on available measurements and product details. A perfect fit is not guaranteed.',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toInsertJson() => {
        'user_id': userId,
        'product_id': productId,
        'measurement_id': measurementId,
        'recommended_size': recommendedSize,
        'alternative_size': alternativeSize,
        'fit_feel': fitFeel,
        'compatibility_score': compatibilityScore,
        'confidence_level': confidenceLevel,
        'reasoning': reasoning,
        'size_evaluations': sizeEvaluations.map((e) => e.toJson()).toList(),
        'measurement_comparison':
            measurementComparison.map((e) => e.toJson()).toList(),
        'missing_information': missingInformation,
        'disclaimer': disclaimer,
      };
}
