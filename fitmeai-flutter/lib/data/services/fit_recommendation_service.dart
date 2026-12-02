import '../../domain/fit_intelligence_engine.dart';
import '../models/analysis_history_item.dart';
import '../models/body_measurement.dart';
import '../models/fit_recommendation.dart';
import '../models/product_info.dart';
import 'supabase_gateway.dart';

class FitRecommendationResult {
  const FitRecommendationResult({
    required this.product,
    required this.recommendation,
  });

  final ProductInfo product;
  final FitRecommendation recommendation;
}

class FitRecommendationService {
  FitRecommendationService({FitIntelligenceEngine? engine})
      : _engine = engine ?? const FitIntelligenceEngine();

  final FitIntelligenceEngine _engine;

  Future<FitRecommendation> generateRecommendation({
    required String userId,
    required ProductInfo product,
    required BodyMeasurement? activeMeasurement,
  }) async {
    if (product.id != null) {
      try {
        final res = await SupabaseGateway.client.functions.invoke(
          'recommend-fit',
          body: {'product_id': product.id},
        );
        if (res.data is Map<String, dynamic> &&
            (res.data as Map<String, dynamic>)['recommendation']
                is Map<String, dynamic>) {
          return FitRecommendation.fromJson(
            (res.data as Map<String, dynamic>)['recommendation']
                as Map<String, dynamic>,
          );
        }
      } catch (_) {
        // Fallback to deterministic FitIntelligenceEngine + direct RLS table insert
      }
    }

    final localEval = _engine.evaluate(
      userId: userId,
      body: activeMeasurement,
      product: product,
    );

    if (product.id == null) {
      return localEval;
    }

    final client = SupabaseGateway.client;
    final savedRec = await client
        .from('fit_recommendations')
        .insert(localEval.toInsertJson())
        .select()
        .single();

    final rec = FitRecommendation.fromJson(savedRec);

    await client.from('analysis_history').insert({
      'user_id': userId,
      'product_id': product.id,
      'recommendation_id': rec.id,
      'source_url': product.sourceUrl,
      'brand': product.brand,
      'product_name': product.productName,
      'category': product.category.dbValue,
      'recommended_size': rec.recommendedSize,
      'confidence_level': rec.confidenceLevel,
    });

    return rec;
  }

  Future<List<AnalysisHistoryItem>> fetchHistory(String userId) async {
    final rows = await SupabaseGateway.client
        .from('analysis_history')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(50);

    return (rows as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(AnalysisHistoryItem.fromJson)
        .toList();
  }

  Future<FitRecommendationResult?> fetchHistoryDetail({
    required String userId,
    required AnalysisHistoryItem item,
  }) async {
    if (item.productId == null || item.recommendationId == null) return null;

    final client = SupabaseGateway.client;
    final productRow = await client
        .from('products')
        .select()
        .eq('id', item.productId!)
        .eq('user_id', userId)
        .maybeSingle();

    final recRow = await client
        .from('fit_recommendations')
        .select()
        .eq('id', item.recommendationId!)
        .eq('user_id', userId)
        .maybeSingle();

    if (productRow == null || recRow == null) return null;

    final chartRows = await client
        .from('product_size_charts')
        .select()
        .eq('product_id', item.productId!)
        .eq('user_id', userId)
        .order('size_order', ascending: true);

    final chart = (chartRows as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(ProductSizeChartRow.fromJson)
        .toList();

    return FitRecommendationResult(
      product: ProductInfo.fromJson(productRow, sizeChart: chart),
      recommendation: FitRecommendation.fromJson(recRow),
    );
  }

  Future<void> deleteHistoryItem({
    required String userId,
    required String historyId,
  }) async {
    await SupabaseGateway.client
        .from('analysis_history')
        .delete()
        .eq('id', historyId)
        .eq('user_id', userId);
  }
}
