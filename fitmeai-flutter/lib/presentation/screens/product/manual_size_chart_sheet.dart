import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../data/models/product_info.dart';

class ManualSizeChartSheet extends StatefulWidget {
  const ManualSizeChartSheet({
    super.key,
    required this.initialProduct,
    required this.useUsUnits,
  });

  final ProductInfo initialProduct;
  final bool useUsUnits;

  @override
  State<ManualSizeChartSheet> createState() => _ManualSizeChartSheetState();
}

class _ManualSizeChartSheetState extends State<ManualSizeChartSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _brandCtrl;
  late final TextEditingController _nameCtrl;
  late ProductCategory _category;
  late FabricStretch _stretch;
  late CutFit _cut;
  late String _basis;
  late bool _inputInches;

  final List<_EditableSizeRow> _rows = [];

  @override
  void initState() {
    super.initState();
    final p = widget.initialProduct;
    _brandCtrl = TextEditingController(text: p.brand ?? '');
    _nameCtrl = TextEditingController(text: p.productName);
    _category = p.category;
    _stretch = p.fabricStretch;
    _cut = p.cutFit;
    _basis = p.sizeChart.firstOrNull?.measurementBasis ?? 'body_chart';
    _inputInches = widget.useUsUnits;

    if (p.sizeChart.isNotEmpty) {
      for (final row in p.sizeChart) {
        _rows.add(_EditableSizeRow.fromModel(row, inches: _inputInches));
      }
    } else {
      for (final size in const ['XS', 'S', 'M', 'L', 'XL']) {
        _rows.add(_EditableSizeRow(sizeLabel: size));
      }
    }
  }

  @override
  void dispose() {
    _brandCtrl.dispose();
    _nameCtrl.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _addRow() {
    setState(() {
      _rows.add(_EditableSizeRow(sizeLabel: 'XXL'));
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final chartRows = <ProductSizeChartRow>[];
    for (var i = 0; i < _rows.length; i++) {
      final row = _rows[i].toModel(
        order: i,
        basis: _basis,
        inches: _inputInches,
      );
      if (row != null) chartRows.add(row);
    }

    if (chartRows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter measurements for at least one size row.'),
          backgroundColor: AppTheme.statusError,
        ),
      );
      return;
    }

    final updated = widget.initialProduct.copyWith(
      brand: _brandCtrl.text.trim().isEmpty ? null : _brandCtrl.text.trim(),
      productName: _nameCtrl.text.trim(),
      category: _category,
      fabricStretch: _stretch,
      cutFit: _cut,
      availableSizes: chartRows.map((e) => e.sizeLabel).toList(),
      sizeChart: chartRows,
      extractionStatus: 'manual',
      extractionNotes: 'Size chart entered or verified manually by customer.',
    );

    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    final unit = _inputInches ? 'in' : 'cm';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product & Size Chart Input'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _brandCtrl,
              decoration: const InputDecoration(
                labelText: 'Brand Name',
                hintText: 'e.g., Reformation, J.Crew, Madewell',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameCtrl,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Product name is required.' : null,
              decoration: const InputDecoration(
                labelText: 'Product Name *',
                hintText: 'e.g., Linen Midi Wrap Dress',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ProductCategory>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: ProductCategory.values
                  .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<FabricStretch>(
                    initialValue: _stretch,
                    decoration: const InputDecoration(labelText: 'Fabric Stretch'),
                    items: FabricStretch.values
                        .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _stretch = v);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<CutFit>(
                    initialValue: _cut,
                    decoration: const InputDecoration(labelText: 'Cut / Intended Fit'),
                    items: CutFit.values
                        .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _cut = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _basis,
                    decoration: const InputDecoration(labelText: 'Chart Type'),
                    items: const [
                      DropdownMenuItem(
                        value: 'body_chart',
                        child: Text('Body Size Chart'),
                      ),
                      DropdownMenuItem(
                        value: 'garment_flat',
                        child: Text('Garment Measurements'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _basis = v);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('in')),
                    ButtonSegment(value: false, label: Text('cm')),
                  ],
                  selected: {_inputInches},
                  onSelectionChanged: (s) => setState(() => _inputInches = s.first),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Size Chart Rows ($unit)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton.icon(
                  onPressed: _addRow,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Size'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ..._rows.asMap().entries.map((entry) {
              final idx = entry.key;
              final row = entry.value;
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 80,
                            child: TextFormField(
                              controller: row.sizeCtrl,
                              decoration: const InputDecoration(labelText: 'Size'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: row.bustCtrl,
                              decoration: InputDecoration(
                                labelText: 'Bust ($unit)',
                                hintText: _inputInches ? '34-35' : '86-89',
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _rows.length <= 1
                                ? null
                                : () => setState(() => _rows.removeAt(idx)),
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: row.waistCtrl,
                              decoration: InputDecoration(
                                labelText: 'Waist ($unit)',
                                hintText: _inputInches ? '27-28' : '68-71',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: row.hipsCtrl,
                              decoration: InputDecoration(
                                labelText: 'Hips ($unit)',
                                hintText: _inputInches ? '37-38' : '94-97',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: row.shoulderCtrl,
                              decoration: InputDecoration(
                                labelText: 'Shldr ($unit)',
                                hintText: _inputInches ? '15' : '38',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _save,
              child: const Text('Save Product & Size Chart'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditableSizeRow {
  _EditableSizeRow({
    required String sizeLabel,
    String bust = '',
    String waist = '',
    String hips = '',
    String shoulder = '',
  })  : sizeCtrl = TextEditingController(text: sizeLabel),
        bustCtrl = TextEditingController(text: bust),
        waistCtrl = TextEditingController(text: waist),
        hipsCtrl = TextEditingController(text: hips),
        shoulderCtrl = TextEditingController(text: shoulder);

  final TextEditingController sizeCtrl;
  final TextEditingController bustCtrl;
  final TextEditingController waistCtrl;
  final TextEditingController hipsCtrl;
  final TextEditingController shoulderCtrl;

  factory _EditableSizeRow.fromModel(
    ProductSizeChartRow row, {
    required bool inches,
  }) {
    String fmt(double? min, double? max) {
      if (min == null && max == null) return '';
      double c(double v) => inches ? UnitConverter.cmToInches(v) : v;
      if (min != null && max != null && min != max) {
        return '${c(min).toStringAsFixed(1)}-${c(max).toStringAsFixed(1)}';
      }
      return c((min ?? max)!).toStringAsFixed(1);
    }

    return _EditableSizeRow(
      sizeLabel: row.sizeLabel,
      bust: fmt(row.bustMinCm, row.bustMaxCm),
      waist: fmt(row.waistMinCm, row.waistMaxCm),
      hips: fmt(row.hipsMinCm, row.hipsMaxCm),
      shoulder: fmt(row.shoulderCm, row.shoulderCm),
    );
  }

  ProductSizeChartRow? toModel({
    required int order,
    required String basis,
    required bool inches,
  }) {
    final label = sizeCtrl.text.trim().toUpperCase();
    if (label.isEmpty) return null;

    (double?, double?) parseRange(String raw) {
      final nums = RegExp(r'\d+(?:\.\d+)?')
          .allMatches(raw)
          .map((m) => double.tryParse(m.group(0) ?? ''))
          .whereType<double>()
          .toList();
      if (nums.isEmpty) return (null, null);
      double toCm(double v) => inches ? UnitConverter.inchesToCm(v) : v;
      if (nums.length == 1) {
        final v = toCm(nums.first);
        return (v, v);
      }
      final low = nums.reduce((a, b) => a < b ? a : b);
      final high = nums.reduce((a, b) => a > b ? a : b);
      return (toCm(low), toCm(high));
    }

    final (bMin, bMax) = parseRange(bustCtrl.text);
    final (wMin, wMax) = parseRange(waistCtrl.text);
    final (hMin, hMax) = parseRange(hipsCtrl.text);
    final (sh, _) = parseRange(shoulderCtrl.text);

    if (bMin == null && wMin == null && hMin == null && sh == null) {
      return null;
    }

    return ProductSizeChartRow(
      sizeLabel: label,
      sizeOrder: order,
      measurementBasis: basis,
      bustMinCm: bMin,
      bustMaxCm: bMax,
      waistMinCm: wMin,
      waistMaxCm: wMax,
      hipsMinCm: hMin,
      hipsMaxCm: hMax,
      shoulderCm: sh,
      source: 'manual',
    );
  }

  void dispose() {
    sizeCtrl.dispose();
    bustCtrl.dispose();
    waistCtrl.dispose();
    hipsCtrl.dispose();
    shoulderCtrl.dispose();
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
