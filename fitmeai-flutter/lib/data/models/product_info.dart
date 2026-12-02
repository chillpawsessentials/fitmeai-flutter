enum ProductCategory {
  dress,
  top;

  String get dbValue => name;
  String get label => this == dress ? "Women's Dress" : "Women's Top";

  static ProductCategory fromString(String? raw) {
    return raw?.toLowerCase() == 'top' ? ProductCategory.top : ProductCategory.dress;
  }
}

enum FabricStretch {
  none,
  low,
  medium,
  high,
  unknown;

  String get dbValue => name;
  String get label => switch (this) {
        none => 'No Stretch',
        low => 'Slight Stretch',
        medium => 'Medium Stretch',
        high => 'High Stretch',
        unknown => 'Unknown Stretch',
      };

  static FabricStretch fromString(String? raw) {
    return FabricStretch.values.firstWhere(
      (e) => e.name == raw?.toLowerCase(),
      orElse: () => FabricStretch.unknown,
    );
  }
}

enum CutFit {
  slim,
  tailored,
  regular,
  relaxed,
  oversized,
  unknown;

  String get dbValue => name;
  String get label => switch (this) {
        slim => 'Slim / Fitted',
        tailored => 'Tailored',
        regular => 'Regular Fit',
        relaxed => 'Relaxed Fit',
        oversized => 'Oversized',
        unknown => 'Unknown Cut',
      };

  static CutFit fromString(String? raw) {
    return CutFit.values.firstWhere(
      (e) => e.name == raw?.toLowerCase(),
      orElse: () => CutFit.unknown,
    );
  }
}

class FabricComponent {
  const FabricComponent({required this.material, this.percentage});

  final String material;
  final int? percentage;

  String get display =>
      percentage != null ? '$percentage% ${_capitalize(material)}' : _capitalize(material);

  static String _capitalize(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

  factory FabricComponent.fromJson(Map<String, dynamic> json) {
    return FabricComponent(
      material: (json['material'] as String?) ?? 'unknown',
      percentage: (json['percentage'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'material': material,
        'percentage': percentage,
      };
}

class ProductSizeChartRow {
  const ProductSizeChartRow({
    this.id,
    this.productId,
    required this.sizeLabel,
    this.sizeOrder = 0,
    this.measurementBasis = 'body_chart',
    this.bustMinCm,
    this.bustMaxCm,
    this.waistMinCm,
    this.waistMaxCm,
    this.hipsMinCm,
    this.hipsMaxCm,
    this.shoulderCm,
    this.garmentLengthCm,
    this.source = 'extracted',
  });

  final String? id;
  final String? productId;
  final String sizeLabel;
  final int sizeOrder;
  final String measurementBasis; // 'body_chart' | 'garment_flat' | 'unknown'
  final double? bustMinCm;
  final double? bustMaxCm;
  final double? waistMinCm;
  final double? waistMaxCm;
  final double? hipsMinCm;
  final double? hipsMaxCm;
  final double? shoulderCm;
  final double? garmentLengthCm;
  final String source; // 'extracted' | 'manual'

  factory ProductSizeChartRow.fromJson(Map<String, dynamic> json) {
    return ProductSizeChartRow(
      id: json['id'] as String?,
      productId: json['product_id'] as String?,
      sizeLabel: (json['size_label'] as String?) ?? '',
      sizeOrder: (json['size_order'] as num?)?.toInt() ?? 0,
      measurementBasis: (json['measurement_basis'] as String?) ?? 'body_chart',
      bustMinCm: (json['bust_min_cm'] as num?)?.toDouble(),
      bustMaxCm: (json['bust_max_cm'] as num?)?.toDouble(),
      waistMinCm: (json['waist_min_cm'] as num?)?.toDouble(),
      waistMaxCm: (json['waist_max_cm'] as num?)?.toDouble(),
      hipsMinCm: (json['hips_min_cm'] as num?)?.toDouble(),
      hipsMaxCm: (json['hips_max_cm'] as num?)?.toDouble(),
      shoulderCm: (json['shoulder_cm'] as num?)?.toDouble(),
      garmentLengthCm: (json['garment_length_cm'] as num?)?.toDouble(),
      source: (json['source'] as String?) ?? 'extracted',
    );
  }

  Map<String, dynamic> toJson({String? productIdOverride, String? userId}) => {
        if (productIdOverride != null || productId != null)
          'product_id': productIdOverride ?? productId,
        if (userId != null) 'user_id': userId,
        'size_label': sizeLabel,
        'size_order': sizeOrder,
        'measurement_basis': measurementBasis,
        'bust_min_cm': bustMinCm,
        'bust_max_cm': bustMaxCm,
        'waist_min_cm': waistMinCm,
        'waist_max_cm': waistMaxCm,
        'hips_min_cm': hipsMinCm,
        'hips_max_cm': hipsMaxCm,
        'shoulder_cm': shoulderCm,
        'garment_length_cm': garmentLengthCm,
        'source': source,
      };
}

class ProductInfo {
  const ProductInfo({
    this.id,
    this.userId,
    required this.sourceUrl,
    this.canonicalUrl,
    this.brand,
    required this.productName,
    required this.category,
    this.imageUrl,
    this.fabricComposition = const [],
    this.fabricStretch = FabricStretch.unknown,
    this.cutFit = CutFit.unknown,
    this.availableSizes = const [],
    this.sizeChart = const [],
    this.extractionStatus = 'manual',
    this.extractionNotes,
    this.robotsAllowed,
    this.createdAt,
  });

  final String? id;
  final String? userId;
  final String sourceUrl;
  final String? canonicalUrl;
  final String? brand;
  final String productName;
  final ProductCategory category;
  final String? imageUrl;
  final List<FabricComponent> fabricComposition;
  final FabricStretch fabricStretch;
  final CutFit cutFit;
  final List<String> availableSizes;
  final List<ProductSizeChartRow> sizeChart;
  final String extractionStatus; // 'complete' | 'partial' | 'blocked' | 'manual'
  final String? extractionNotes;
  final bool? robotsAllowed;
  final DateTime? createdAt;

  factory ProductInfo.fromJson(
    Map<String, dynamic> json, {
    List<ProductSizeChartRow> sizeChart = const [],
  }) {
    final compList = (json['fabric_composition'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(FabricComponent.fromJson)
        .toList();

    final sizes = (json['available_sizes'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();

    return ProductInfo(
      id: json['id'] as String?,
      userId: json['user_id'] as String?,
      sourceUrl: (json['source_url'] as String?) ?? '',
      canonicalUrl: json['canonical_url'] as String?,
      brand: json['brand'] as String?,
      productName: (json['product_name'] as String?) ?? 'Untitled Product',
      category: ProductCategory.fromString(json['category'] as String?),
      imageUrl: json['image_url'] as String?,
      fabricComposition: compList,
      fabricStretch: FabricStretch.fromString(json['fabric_stretch'] as String?),
      cutFit: CutFit.fromString(json['cut_fit'] as String?),
      availableSizes: sizes,
      sizeChart: sizeChart,
      extractionStatus: (json['extraction_status'] as String?) ?? 'manual',
      extractionNotes: json['extraction_notes'] as String?,
      robotsAllowed: json['robots_allowed'] as bool?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toInsertJson(String userId) => {
        'user_id': userId,
        'source_url': sourceUrl,
        'canonical_url': canonicalUrl ?? sourceUrl,
        'brand': brand,
        'product_name': productName,
        'category': category.dbValue,
        'image_url': imageUrl,
        'fabric_composition': fabricComposition.map((e) => e.toJson()).toList(),
        'fabric_stretch': fabricStretch.dbValue,
        'cut_fit': cutFit.dbValue,
        'available_sizes': availableSizes,
        'extraction_status': extractionStatus,
        'extraction_notes': extractionNotes,
        'robots_allowed': robotsAllowed,
      };

  ProductInfo copyWith({
    String? id,
    String? brand,
    String? productName,
    ProductCategory? category,
    String? imageUrl,
    List<FabricComponent>? fabricComposition,
    FabricStretch? fabricStretch,
    CutFit? cutFit,
    List<String>? availableSizes,
    List<ProductSizeChartRow>? sizeChart,
    String? extractionStatus,
    String? extractionNotes,
  }) {
    return ProductInfo(
      id: id ?? this.id,
      userId: userId,
      sourceUrl: sourceUrl,
      canonicalUrl: canonicalUrl,
      brand: brand ?? this.brand,
      productName: productName ?? this.productName,
      category: category ?? this.category,
      imageUrl: imageUrl ?? this.imageUrl,
      fabricComposition: fabricComposition ?? this.fabricComposition,
      fabricStretch: fabricStretch ?? this.fabricStretch,
      cutFit: cutFit ?? this.cutFit,
      availableSizes: availableSizes ?? this.availableSizes,
      sizeChart: sizeChart ?? this.sizeChart,
      extractionStatus: extractionStatus ?? this.extractionStatus,
      extractionNotes: extractionNotes ?? this.extractionNotes,
      robotsAllowed: robotsAllowed,
      createdAt: createdAt,
    );
  }
}
