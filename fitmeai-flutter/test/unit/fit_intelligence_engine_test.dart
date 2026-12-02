import 'package:fitmeai/data/models/body_measurement.dart';
import 'package:fitmeai/data/models/product_info.dart';
import 'package:fitmeai/domain/fit_intelligence_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = FitIntelligenceEngine();

  final sampleChart = [
    const ProductSizeChartRow(
      sizeLabel: 'XS',
      sizeOrder: 0,
      bustMinCm: 81,
      bustMaxCm: 84,
      waistMinCm: 63,
      waistMaxCm: 66,
      hipsMinCm: 89,
      hipsMaxCm: 92,
    ),
    const ProductSizeChartRow(
      sizeLabel: 'S',
      sizeOrder: 1,
      bustMinCm: 86,
      bustMaxCm: 89,
      waistMinCm: 68,
      waistMaxCm: 71,
      hipsMinCm: 94,
      hipsMaxCm: 97,
    ),
    const ProductSizeChartRow(
      sizeLabel: 'M',
      sizeOrder: 2,
      bustMinCm: 91,
      bustMaxCm: 95,
      waistMinCm: 73,
      waistMaxCm: 77,
      hipsMinCm: 99,
      hipsMaxCm: 103,
    ),
  ];

  test('returns insufficient confidence when body measurements are missing', () {
    final product = ProductInfo(
      id: 'prod-1',
      sourceUrl: 'https://example.com/dress',
      productName: 'Wrap Dress',
      category: ProductCategory.dress,
      sizeChart: sampleChart,
    );

    final rec = engine.evaluate(userId: 'user-1', body: null, product: product);
    expect(rec.confidenceLevel, 'insufficient');
    expect(rec.recommendedSize, isNull);
    expect(rec.missingInformation, isNotEmpty);
  });

  test('selects best matching dress size and provides alternative', () {
    const body = BodyMeasurement(
      id: 'm-1',
      userId: 'user-1',
      bustCm: 88.0,
      waistCm: 70.0,
      hipsCm: 96.0,
    );

    final product = ProductInfo(
      id: 'prod-2',
      sourceUrl: 'https://example.com/midi-dress',
      brand: 'Atelier',
      productName: 'Silk Midi Dress',
      category: ProductCategory.dress,
      fabricComposition: const [FabricComponent(material: 'silk', percentage: 100)],
      fabricStretch: FabricStretch.none,
      cutFit: CutFit.tailored,
      sizeChart: sampleChart,
    );

    final rec = engine.evaluate(userId: 'user-1', body: body, product: product);
    expect(rec.recommendedSize, 'S');
    expect(rec.alternativeSize, isNotNull);
    expect(rec.confidenceLevel, 'high');
    expect(rec.fitFeel, 'regular');
    expect(rec.measurementComparison.length, 3);
  });

  test('accounts for high stretch when body is slightly above chart max', () {
    const body = BodyMeasurement(
      id: 'm-2',
      userId: 'user-1',
      bustCm: 91.5,
      waistCm: 72.0,
      shoulderWidthCm: 39.0,
    );

    final topChart = [
      const ProductSizeChartRow(
        sizeLabel: 'S',
        sizeOrder: 0,
        bustMinCm: 85,
        bustMaxCm: 89,
        waistMinCm: 67,
        waistMaxCm: 70,
        shoulderCm: 38,
      ),
      const ProductSizeChartRow(
        sizeLabel: 'M',
        sizeOrder: 1,
        bustMinCm: 90,
        bustMaxCm: 95,
        waistMinCm: 72,
        waistMaxCm: 76,
        shoulderCm: 40,
      ),
    ];

    final product = ProductInfo(
      id: 'prod-3',
      sourceUrl: 'https://example.com/rib-top',
      productName: 'Ribbed Knit Top',
      category: ProductCategory.top,
      fabricComposition: const [
        FabricComponent(material: 'cotton', percentage: 90),
        FabricComponent(material: 'elastane', percentage: 10),
      ],
      fabricStretch: FabricStretch.high,
      cutFit: CutFit.slim,
      sizeChart: topChart,
    );

    final rec = engine.evaluate(userId: 'user-1', body: body, product: product);
    expect(rec.recommendedSize, 'M');
    expect(rec.confidenceLevel, 'high');
  });
}
