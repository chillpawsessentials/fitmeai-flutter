import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../data/models/fit_recommendation.dart';
import '../../../data/models/product_info.dart';
import '../../state/app_state_scope.dart';
import '../../widgets/fit_badges.dart';

class AnalysisResultScreen extends StatelessWidget {
  const AnalysisResultScreen({
    super.key,
    required this.product,
    required this.recommendation,
  });

  final ProductInfo product;
  final FitRecommendation recommendation;

  Future<void> _openSourceUrl(BuildContext context) async {
    final uri = Uri.tryParse(product.sourceUrl);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open product URL.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final useUs = AppStateScope.of(context).useUsUnits;
    final rec = recommendation;

    return Scaffold(
      appBar: AppBar(title: const Text('Fit Recommendation')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // Product header
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  if (product.imageUrl != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        product.imageUrl!,
                        width: 72,
                        height: 92,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _ThumbFallback(),
                      ),
                    )
                  else
                    _ThumbFallback(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (product.brand != null)
                          Text(
                            product.brand!.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: AppTheme.accentRose,
                            ),
                          ),
                        Text(
                          product.productName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          [
                            product.category.label,
                            if (product.fabricStretch != FabricStretch.unknown)
                            product.fabricStretch.label,
                        if (product.cutFit != CutFit.unknown)
                            product.cutFit.label,
                            ].join(' • '),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Recommended size hero card
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: rec.isInsufficient
                    ? [const Color(0xFF54474D), const Color(0xFF362D32)]
                    : [AppTheme.primaryPlum, const Color(0xFF532837)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Text(
                  rec.isInsufficient ? 'MORE DETAILS NEEDED' : 'RECOMMENDED SIZE',
                  style: const TextStyle(
                    color: Color(0xFFEBD3CC),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.3,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    rec.recommendedSize ?? '—',
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.primaryPlum,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    StatusPill(
                      label: confidenceLabel(rec.confidenceLevel),
                      color: Colors.white,
                    ),
                    if (!rec.isInsufficient)
                      StatusPill(
                        label: 'Expected Feel: ${rec.fitFeel.toUpperCase()}',
                        color: const Color(0xFFFAD7DE),
                      ),
                    if (rec.compatibilityScore != null)
                      StatusPill(
                        label: '${rec.compatibilityScore!.toStringAsFixed(0)}% Match',
                        color: const Color(0xFFD5F3E5),
                      ),
                  ],
                ),
                if (rec.alternativeSize != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Alternative Size: ${rec.alternativeSize}',
                    style: const TextStyle(
                      color: Color(0xFFF5E5E0),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Fit explanation
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Why This Result Was Selected',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(rec.reasoning, style: Theme.of(context).textTheme.bodyLarge),
                ],
              ),
            ),
          ),

          if (rec.measurementComparison.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Measurement Comparison',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    ...rec.measurementComparison.map((c) {
                      final userStr = UnitConverter.formatLength(
                        c.userCm,
                        useUsUnits: useUs,
                      );
                      final minStr = c.chartMinCm != null
                          ? UnitConverter.formatLength(c.chartMinCm!, useUsUnits: useUs)
                          : '—';
                      final maxStr = c.chartMaxCm != null
                          ? UnitConverter.formatLength(c.chartMaxCm!, useUsUnits: useUs)
                          : minStr;
                      final rangeStr = minStr == maxStr ? minStr : '$minStr – $maxStr';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.metric,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    'You: $userStr • Size chart: $rangeStr',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            StatusPill(
                              label: _formatStatus(c.status),
                              color: _statusColor(c.status),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ],

          if (rec.sizeEvaluations.length > 1) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'All Evaluated Sizes',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    ...rec.sizeEvaluations.map(
                      (s) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 52,
                              child: Text(
                                s.sizeLabel,
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            Expanded(
                              child: LinearProgressIndicator(
                                value: (s.score / 100).clamp(0.0, 1.0),
                                minHeight: 8,
                                borderRadius: BorderRadius.circular(6),
                                backgroundColor: AppTheme.surfaceBlush,
                                color: s.sizeLabel == rec.recommendedSize
                                    ? AppTheme.accentRose
                                    : AppTheme.primaryPlum.withValues(alpha: 0.45),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${s.score.toStringAsFixed(0)}% (${s.fitFeel})',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          if (rec.missingInformation.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.statusWarning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppTheme.statusWarning.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Missing Information Affecting Accuracy',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.statusWarning,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...rec.missingInformation.map(
                    (m) => Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text('• $m', style: const TextStyle(fontSize: 12.5)),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),
          Text(
            rec.disclaimer,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          if (product.sourceUrl.startsWith('http'))
            OutlinedButton.icon(
              onPressed: () => _openSourceUrl(context),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open Product Source Page'),
            ),
        ],
      ),
    );
  }

  String _formatStatus(String status) {
    return switch (status) {
      'ideal' => 'Ideal Fit',
      'snug' => 'Snug',
      'too_tight' => 'Too Tight',
      'relaxed' => 'Relaxed',
      'too_loose' => 'Loose',
      _ => status,
    };
  }

  Color _statusColor(String status) {
    return switch (status) {
      'ideal' => AppTheme.statusSuccess,
      'snug' => AppTheme.statusWarning,
      'too_tight' => AppTheme.statusError,
      'relaxed' => AppTheme.statusInfo,
      _ => AppTheme.textMuted,
    };
  }
}

class _ThumbFallback extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 92,
      decoration: BoxDecoration(
        color: AppTheme.surfaceBlush,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.checkroom_rounded, color: AppTheme.accentRose, size: 30),
    );
  }
}
