import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/product_info.dart';
import '../../state/app_state_scope.dart';
import '../../widgets/fit_badges.dart';
import 'analysis_result_screen.dart';
import 'manual_size_chart_sheet.dart';

class AnalyzeProductScreen extends StatefulWidget {
  const AnalyzeProductScreen({super.key});

  @override
  State<AnalyzeProductScreen> createState() => _AnalyzeProductScreenState();
}

class _AnalyzeProductScreenState extends State<AnalyzeProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _urlCtrl = TextEditingController();
  ProductCategory _categoryHint = ProductCategory.dress;
  ProductInfo? _analyzedProduct;
  bool _loading = false;

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchProduct() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final product = await AppStateScope.read(context).analyzeProductUrl(
        url: _urlCtrl.text.trim(),
        categoryHint: _categoryHint,
      );
      if (mounted) {
        setState(() {
          _analyzedProduct = product;
          _categoryHint = product.category;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error analyzing URL: $e'),
            backgroundColor: AppTheme.statusError,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openManualEditor({ProductInfo? initial}) async {
    final base = initial ??
        ProductInfo(
          sourceUrl: _urlCtrl.text.trim().isEmpty
              ? 'https://manual-entry.fitmeai.app'
              : _urlCtrl.text.trim(),
          productName: '',
          category: _categoryHint,
          extractionStatus: 'manual',
        );

    final updated = await Navigator.of(context).push<ProductInfo>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ManualSizeChartSheet(
          initialProduct: base,
          useUsUnits: AppStateScope.read(context).useUsUnits,
        ),
      ),
    );

    if (updated == null || !mounted) return;
    setState(() => _loading = true);
    try {
      final saved =
          await AppStateScope.read(context).saveProductWithSizeChart(updated);
      if (mounted) {
        setState(() => _analyzedProduct = saved);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Product details & size chart saved.'),
            backgroundColor: AppTheme.statusSuccess,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save product: $e'),
            backgroundColor: AppTheme.statusError,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _runFitAnalysis() async {
    final product = _analyzedProduct;
    if (product == null) return;
    setState(() => _loading = true);
    try {
      final rec = await AppStateScope.read(context).runFitRecommendation(product);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AnalysisResultScreen(
            product: product,
            recommendation: rec,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Fit analysis error: $e'),
            backgroundColor: AppTheme.statusError,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final useUs = appState.useUsUnits;
    final hasMeasurements = appState.activeMeasurement?.hasCoreMeasurements ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Analyze Product URL')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (!hasMeasurements)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.statusWarning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppTheme.statusWarning.withValues(alpha: 0.3),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: AppTheme.statusWarning),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Add your body measurements in the Profile tab to unlock personalized fit recommendations.',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Paste a Women\'s Dress or Top URL',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'FitMeAI retrieves product-specific sizing, fabric composition, stretch, and cut when permitted by the store.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    SegmentedButton<ProductCategory>(
                      segments: const [
                        ButtonSegment(
                          value: ProductCategory.dress,
                          label: Text("Women's Dress"),
                          icon: Icon(Icons.dry_cleaning_outlined),
                        ),
                        ButtonSegment(
                          value: ProductCategory.top,
                          label: Text("Women's Top"),
                          icon: Icon(Icons.checkroom_outlined),
                        ),
                      ],
                      selected: {_categoryHint},
                      onSelectionChanged: (sel) =>
                          setState(() => _categoryHint = sel.first),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _urlCtrl,
                      keyboardType: TextInputType.url,
                      validator: Validators.validateProductUrl,
                      decoration: const InputDecoration(
                        labelText: 'Product Page URL',
                        hintText: 'https://www.brand.com/products/midi-wrap-dress',
                        prefixIcon: Icon(Icons.link_rounded),
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _loading ? null : _fetchProduct,
                      icon: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.search_rounded),
                      label: Text(_loading ? 'Analyzing Product...' : 'Analyze Product URL'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _loading
                          ? null
                          : () => _openManualEditor(initial: _analyzedProduct),
                      icon: const Icon(Icons.table_chart_outlined),
                      label: const Text('Enter Size Chart Manually'),
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (_analyzedProduct != null) ...[
            const SizedBox(height: 18),
            _ProductPreviewCard(
              product: _analyzedProduct!,
              useUsUnits: useUs,
              busy: _loading,
              onEditChart: () => _openManualEditor(initial: _analyzedProduct),
              onRunFit: _runFitAnalysis,
            ),
          ],
        ],
      ),
    );
  }
}

class _ProductPreviewCard extends StatelessWidget {
  const _ProductPreviewCard({
    required this.product,
    required this.useUsUnits,
    required this.busy,
    required this.onEditChart,
    required this.onRunFit,
  });

  final ProductInfo product;
  final bool useUsUnits;
  final bool busy;
  final VoidCallback onEditChart;
  final VoidCallback onRunFit;

  @override
  Widget build(BuildContext context) {
    final isBlocked = product.extractionStatus == 'blocked';
    final hasChart = product.sizeChart.isNotEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (product.imageUrl != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      product.imageUrl!,
                      width: 78,
                      height: 100,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _PlaceholderThumb(),
                    ),
                  )
                else
                  _PlaceholderThumb(),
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
                      const SizedBox(height: 2),
                      Text(
                        product.productName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StatusPill(
                            label: product.category.label,
                            color: AppTheme.primaryPlum,
                          ),
                          if (product.fabricStretch != FabricStretch.unknown)
                          StatusPill(
                            label: product.fabricStretch.label,
                            color: AppTheme.statusInfo,
                          ),
                          if (product.cutFit != CutFit.unknown)
                          StatusPill(
                            label: product.cutFit.label,
                            color: AppTheme.accentGold,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (product.fabricComposition.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Fabric: ${product.fabricComposition.map((e) => e.display).join(', ')}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (product.extractionNotes != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (isBlocked || !hasChart
                          ? AppTheme.statusWarning
                          : AppTheme.statusSuccess)
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  product.extractionNotes!,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Product Size Chart (${product.sizeChart.length} sizes)',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextButton.icon(
                  onPressed: busy ? null : onEditChart,
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: Text(hasChart ? 'Edit Chart' : 'Add Chart'),
                ),
              ],
            ),
            if (hasChart) ...[
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: 16,
                  horizontalMargin: 8,
                  columns: [
                    const DataColumn(label: Text('Size')),
                    DataColumn(label: Text('Bust (${useUsUnits ? 'in' : 'cm'})')),
                    DataColumn(label: Text('Waist (${useUsUnits ? 'in' : 'cm'})')),
                    DataColumn(label: Text('Hips (${useUsUnits ? 'in' : 'cm'})')),
                  ],
                  rows: product.sizeChart.map((row) {
                    String fmtRange(double? min, double? max) {
                      if (min == null && max == null) return '—';
                      double conv(double v) =>
                          useUsUnits ? UnitConverter.cmToInches(v) : v;
                      if (min != null && max != null && min != max) {
                        return '${conv(min).toStringAsFixed(1)}–${conv(max).toStringAsFixed(1)}';
                      }
                      return conv((min ?? max)!).toStringAsFixed(1);
                    }

                    return DataRow(
                      cells: [
                        DataCell(Text(row.sizeLabel,
                            style: const TextStyle(fontWeight: FontWeight.w700))),
                        DataCell(Text(fmtRange(row.bustMinCm, row.bustMaxCm))),
                        DataCell(Text(fmtRange(row.waistMinCm, row.waistMaxCm))),
                        DataCell(Text(fmtRange(row.hipsMinCm, row.hipsMaxCm))),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: busy ? null : onRunFit,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Get Fit Recommendation'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaceholderThumb extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 78,
      height: 100,
      decoration: BoxDecoration(
        color: AppTheme.surfaceBlush,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.checkroom_rounded,
        color: AppTheme.accentRose,
        size: 32,
      ),
    );
  }
}
