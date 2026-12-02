import '../data/models/body_measurement.dart';
import '../data/models/fit_recommendation.dart';
import '../data/models/product_info.dart';

/// Deterministic Fit Intelligence Engine comparing a customer's body measurements
/// against a product's specific size chart, garment measurements, fabric stretch,
/// and cut/intended fit. Never fabricates missing data or guarantees perfect fit.
class FitIntelligenceEngine {
  const FitIntelligenceEngine();

  FitRecommendation evaluate({
    required String userId,
    required BodyMeasurement? body,
    required ProductInfo product,
  }) {
    final missing = <String>[];

    if (body == null || !body.hasCoreMeasurements) {
      missing.add(
        'Customer body measurements (at least bust, waist, or hips) are required.',
      );
    }
    if (product.sizeChart.isEmpty) {
      missing.add('Product-specific size chart is missing.');
    }
    if (product.fabricStretch == FabricStretch.unknown) {
      missing.add('Fabric stretch level is not specified.');
    }
    if (product.cutFit == CutFit.unknown) {
      missing.add('Garment cut/intended fit is not specified.');
    }
    if (product.fabricComposition.isEmpty) {
      missing.add('Fabric composition is unknown.');
    }

    if (body == null || !body.hasCoreMeasurements || product.sizeChart.isEmpty) {
      return FitRecommendation(
        userId: userId,
        productId: product.id ?? '',
        measurementId: body?.id,
        recommendedSize: null,
        alternativeSize: null,
        fitFeel: 'unknown',
        compatibilityScore: null,
        confidenceLevel: 'insufficient',
        reasoning:
            'FitMeAI cannot compute a reliable size recommendation without both your verified body measurements and a product-specific size chart. Please provide the missing details below.',
        missingInformation: missing,
      );
    }

    final stretchAllowanceCm = _stretchAllowanceCm(product.fabricStretch);
    final cutEaseCm = _cutEaseCm(product.cutFit);
    final evaluations = <_ScoredSize>[];

    for (final row in product.sizeChart) {
      final isFlatGarment = row.measurementBasis == 'garment_flat';
      final checks = <_WeightedMetric>[];

      final bustCheck = _evaluateMetric(
        metric: 'Bust',
        userCm: body.bustCm,
        minCm: row.bustMinCm,
        maxCm: row.bustMaxCm,
        stretchAllowanceCm: stretchAllowanceCm,
        easeCm: cutEaseCm,
        isFlatGarment: isFlatGarment,
        weight: product.category == ProductCategory.top ? 1.35 : 1.15,
      );
      if (bustCheck != null) checks.add(bustCheck);

      final waistCheck = _evaluateMetric(
        metric: 'Waist',
        userCm: body.waistCm,
        minCm: row.waistMinCm,
        maxCm: row.waistMaxCm,
        stretchAllowanceCm: stretchAllowanceCm,
        easeCm: cutEaseCm * 0.85,
        isFlatGarment: isFlatGarment,
        weight: product.category == ProductCategory.dress ? 1.25 : 1.0,
      );
      if (waistCheck != null) checks.add(waistCheck);

      if (product.category == ProductCategory.dress) {
        final hipsCheck = _evaluateMetric(
          metric: 'Hips',
          userCm: body.hipsCm,
          minCm: row.hipsMinCm,
          maxCm: row.hipsMaxCm,
          stretchAllowanceCm: stretchAllowanceCm,
          easeCm: cutEaseCm,
          isFlatGarment: isFlatGarment,
          weight: 1.25,
        );
        if (hipsCheck != null) checks.add(hipsCheck);
      } else if (body.hipsCm != null &&
          (row.hipsMinCm != null || row.hipsMaxCm != null)) {
        final hipsCheck = _evaluateMetric(
          metric: 'Hips',
          userCm: body.hipsCm,
          minCm: row.hipsMinCm,
          maxCm: row.hipsMaxCm,
          stretchAllowanceCm: stretchAllowanceCm,
          easeCm: cutEaseCm,
          isFlatGarment: isFlatGarment,
          weight: 0.55,
        );
        if (hipsCheck != null) checks.add(hipsCheck);
      }

      final shoulderCheck = _evaluateMetric(
        metric: 'Shoulder',
        userCm: body.shoulderWidthCm,
        minCm: row.shoulderCm,
        maxCm: row.shoulderCm,
        stretchAllowanceCm: stretchAllowanceCm * 0.25,
        easeCm: 1.0,
        isFlatGarment: isFlatGarment,
        weight: product.category == ProductCategory.top ? 1.0 : 0.7,
      );
      if (shoulderCheck != null) checks.add(shoulderCheck);

      if (checks.isEmpty) {
        continue;
      }

      final totalWeight = checks.fold<double>(0, (s, c) => s + c.weight);
      final weightedPenalty =
          checks.fold<double>(0, (s, c) => s + (c.penalty * c.weight)) /
              totalWeight;

      final score =
          double.parse((100.0 - weightedPenalty).clamp(0.0, 100.0).toStringAsFixed(1));

      final tightCount = checks
          .where((c) => c.comparison.status == 'too_tight' || c.comparison.status == 'snug')
          .length;
      final looseCount = checks
          .where((c) => c.comparison.status == 'too_loose' || c.comparison.status == 'relaxed')
          .length;

      final feel = tightCount > looseCount
          ? 'tight'
          : looseCount > tightCount
              ? 'relaxed'
              : 'regular';

      evaluations.add(
        _ScoredSize(
          evaluation: SizeEvaluation(
            sizeLabel: row.sizeLabel,
            score: score,
            fitFeel: feel,
            comparisons: checks.map((c) => c.comparison).toList(),
          ),
          hasTooTightCritical: checks.any((c) => c.comparison.status == 'too_tight'),
        ),
      );
    }

    if (evaluations.isEmpty) {
      missing.add(
        'None of the customer measurements matched the available columns in this size chart.',
      );
      return FitRecommendation(
        userId: userId,
        productId: product.id ?? '',
        measurementId: body.id,
        recommendedSize: null,
        alternativeSize: null,
        fitFeel: 'unknown',
        compatibilityScore: null,
        confidenceLevel: 'insufficient',
        reasoning:
            'Available body measurements do not overlap with the columns provided in this product size chart.',
        missingInformation: missing,
      );
    }

    evaluations.sort((a, b) => b.evaluation.score.compareTo(a.evaluation.score));
    final best = evaluations.first.evaluation;
    final alt = evaluations.length > 1 ? evaluations[1].evaluation : null;

    if (product.category == ProductCategory.dress && body.hipsCm == null) {
      missing.add('Hip measurement is missing (important for dresses).');
    }
    if (product.category == ProductCategory.top && body.shoulderWidthCm == null) {
      missing.add('Shoulder width is missing (helpful for tops).');
    }

    final matchedCount = best.comparisons.length;
    final String confidence;
    if (matchedCount >= 3 &&
        best.score >= 78 &&
        !evaluations.first.hasTooTightCritical &&
        missing.length <= 1) {
      confidence = 'high';
    } else if (matchedCount >= 2 && best.score >= 58) {
      confidence = 'medium';
    } else {
      confidence = 'low';
    }

    final brandPrefix =
        (product.brand != null && product.brand!.isNotEmpty) ? '${product.brand} ' : '';
    final reasoning = StringBuffer()
      ..write('Size ${best.sizeLabel} offers the strongest match ')
      ..write('(${best.score.toStringAsFixed(0)}% compatibility) for this ')
      ..write('$brandPrefix${product.category == ProductCategory.dress ? 'dress' : 'top'} ')
      ..write('across $matchedCount measurement(s), factoring in ')
      ..write('${product.fabricStretch.label.toLowerCase()} and ${product.cutFit.label.toLowerCase()}. ')
      ..write('Expected feel: ${best.fitFeel}.');

    if (evaluations.first.hasTooTightCritical && alt != null) {
      reasoning.write(
        ' Note: one area runs snug on ${best.sizeLabel}; consider ${alt.sizeLabel} if you prefer extra room.',
      );
    }

    return FitRecommendation(
      userId: userId,
      productId: product.id ?? '',
      measurementId: body.id,
      recommendedSize: best.sizeLabel,
      alternativeSize: alt?.sizeLabel,
      fitFeel: best.fitFeel,
      compatibilityScore: best.score,
      confidenceLevel: confidence,
      reasoning: reasoning.toString(),
      sizeEvaluations: evaluations.map((e) => e.evaluation).toList(),
      measurementComparison: best.comparisons,
      missingInformation: missing,
    );
  }

  double _stretchAllowanceCm(FabricStretch stretch) {
    return switch (stretch) {
      FabricStretch.none => 0.0,
      FabricStretch.low => 1.5,
      FabricStretch.medium => 3.5,
      FabricStretch.high => 6.0,
      FabricStretch.unknown => 1.0,
    };
  }

  double _cutEaseCm(CutFit cut) {
    return switch (cut) {
      CutFit.slim => 2.0,
      CutFit.tailored => 3.0,
      CutFit.regular => 4.5,
      CutFit.relaxed => 7.0,
      CutFit.oversized => 10.0,
      CutFit.unknown => 4.0,
    };
  }

  _WeightedMetric? _evaluateMetric({
    required String metric,
    required double? userCm,
    required double? minCm,
    required double? maxCm,
    required double stretchAllowanceCm,
    required double easeCm,
    required bool isFlatGarment,
    required double weight,
  }) {
    if (userCm == null || (minCm == null && maxCm == null)) return null;

    final rawLow = minCm ?? maxCm!;
    final rawHigh = maxCm ?? minCm!;

    // Convert garment-flat spec to effective body fit window by subtracting ease
    final effectiveLow = isFlatGarment ? rawLow - easeCm : rawLow;
    final effectiveHigh =
        (isFlatGarment ? rawHigh - easeCm : rawHigh) + stretchAllowanceCm;
    final mid = (effectiveLow + effectiveHigh) / 2.0;

    final String status;
    final double penalty;
    if (userCm < effectiveLow) {
      final diff = effectiveLow - userCm;
      status = diff > 4.0 ? 'too_loose' : 'relaxed';
      penalty = diff * 5.8;
    } else if (userCm > effectiveHigh) {
      final diff = userCm - effectiveHigh;
      status = diff > 3.0 ? 'too_tight' : 'snug';
      // Being tighter than garment capacity causes a stronger fit issue than slight ease
      penalty = diff * 9.0;
    } else {
      status = 'ideal';
      penalty = (userCm - mid).abs() * 1.1;
    }

    return _WeightedMetric(
      weight: weight,
      penalty: penalty,
      comparison: MeasurementComparison(
        metric: metric,
        userCm: double.parse(userCm.toStringAsFixed(1)),
        chartMinCm: minCm,
        chartMaxCm: maxCm,
        diffFromMidCm: double.parse((userCm - mid).toStringAsFixed(1)),
        status: status,
      ),
    );
  }
}

class _WeightedMetric {
  const _WeightedMetric({
    required this.weight,
    required this.penalty,
    required this.comparison,
  });

  final double weight;
  final double penalty;
  final MeasurementComparison comparison;
}

class _ScoredSize {
  const _ScoredSize({
    required this.evaluation,
    required this.hasTooTightCritical,
  });

  final SizeEvaluation evaluation;
  final bool hasTooTightCritical;
}
