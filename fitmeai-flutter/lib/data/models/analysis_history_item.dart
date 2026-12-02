import 'product_info.dart';

class AnalysisHistoryItem {
  const AnalysisHistoryItem({
    required this.id,
    required this.userId,
    this.productId,
    this.recommendationId,
    required this.sourceUrl,
    this.brand,
    this.productName,
    this.category,
    this.recommendedSize,
    this.confidenceLevel,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String? productId;
  final String? recommendationId;
  final String sourceUrl;
  final String? brand;
  final String? productName;
  final ProductCategory? category;
  final String? recommendedSize;
  final String? confidenceLevel;
  final DateTime createdAt;

  factory AnalysisHistoryItem.fromJson(Map<String, dynamic> json) {
    return AnalysisHistoryItem(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      productId: json['product_id'] as String?,
      recommendationId: json['recommendation_id'] as String?,
      sourceUrl: (json['source_url'] as String?) ?? '',
      brand: json['brand'] as String?,
      productName: json['product_name'] as String?,
      category: json['category'] != null
          ? ProductCategory.fromString(json['category'] as String)
          : null,
      recommendedSize: json['recommended_size'] as String?,
      confidenceLevel: json['confidence_level'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }
}
