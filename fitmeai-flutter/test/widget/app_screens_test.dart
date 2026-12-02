import 'package:fitmeai/app.dart';
import 'package:fitmeai/core/config/app_config.dart';
import 'package:fitmeai/data/models/fit_recommendation.dart';
import 'package:fitmeai/data/models/product_info.dart';
import 'package:fitmeai/presentation/screens/product/analysis_result_screen.dart';
import 'package:fitmeai/presentation/state/app_state.dart';
import 'package:fitmeai/presentation/state/app_state_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _UnconfiguredAppState extends AppState {
  @override
  bool get isInitialized => true;

  @override
  bool get isBackendConfigured => false;

  @override
  Future<void> initialize() async {}
}

void main() {
  testWidgets('displays FitMeAI headline and Supabase setup notice on login',
      (tester) async {
    final state = _UnconfiguredAppState();
    await tester.pumpWidget(FitMeAiApp(appStateOverride: state));
    await tester.pump();

    expect(find.text(AppConfig.appName), findsOneWidget);
    expect(find.text(AppConfig.headline), findsOneWidget);
    expect(find.text('Supabase Backend Not Configured'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });

  testWidgets('renders AnalysisResultScreen with recommended size and disclaimer',
      (tester) async {
    final state = _UnconfiguredAppState();
    const product = ProductInfo(
      id: 'p1',
      sourceUrl: 'https://example.com/dress',
      brand: 'Atelier',
      productName: 'Linen Wrap Dress',
      category: ProductCategory.dress,
      fabricStretch: FabricStretch.low,
      cutFit: CutFit.regular,
    );
    const rec = FitRecommendation(
      id: 'r1',
      userId: 'u1',
      productId: 'p1',
      recommendedSize: 'S',
      alternativeSize: 'M',
      fitFeel: 'regular',
      compatibilityScore: 91.0,
      confidenceLevel: 'high',
      reasoning: 'Size S matches bust, waist, and hips closely.',
      measurementComparison: [
        MeasurementComparison(
          metric: 'Bust',
          userCm: 87.5,
          chartMinCm: 86,
          chartMaxCm: 89,
          diffFromMidCm: 0,
          status: 'ideal',
        ),
      ],
    );

    await tester.pumpWidget(
      AppStateScope(
        state: state,
        child: const MaterialApp(
          home: AnalysisResultScreen(product: product, recommendation: rec),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('S'), findsOneWidget);
    expect(find.text('Alternative Size: M'), findsOneWidget);
    expect(find.text('High Confidence'), findsOneWidget);
    expect(find.textContaining('perfect fit is not guaranteed'), findsOneWidget);
  });
}
