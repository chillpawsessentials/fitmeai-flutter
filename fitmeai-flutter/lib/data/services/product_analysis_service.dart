import 'package:http/http.dart' as http;
import '../../domain/product_page_parser.dart';
import '../models/product_info.dart';
import 'supabase_gateway.dart';

class ProductAnalysisService {
  ProductAnalysisService({ProductPageParser? parser, http.Client? httpClient})
      : _parser = parser ?? const ProductPageParser(),
        _http = httpClient ?? http.Client();

  final ProductPageParser _parser;
  final http.Client _http;

  /// Analyzes a product URL via the Supabase Edge Function first, with a transparent
  /// fallback to direct robots.txt-respecting HTTP parsing if the Edge Function
  /// has not yet been deployed. Never bypasses bot blocks or invents charts.
  Future<ProductInfo> analyzeProductUrl({
    required String userId,
    required String url,
    required ProductCategory categoryHint,
  }) async {
    try {
      final res = await SupabaseGateway.client.functions.invoke(
        'analyze-product-url',
        body: {
          'url': url.trim(),
          'category_hint': categoryHint.dbValue,
        },
      );

      if (res.data is Map<String, dynamic>) {
        final data = res.data as Map<String, dynamic>;
        final chartList = (data['size_chart'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(ProductSizeChartRow.fromJson)
            .toList();

        if (data['product'] is Map<String, dynamic>) {
          return ProductInfo.fromJson(
            data['product'] as Map<String, dynamic>,
            sizeChart: chartList,
          );
        }

        // Blocked or partial response returned cleanly before DB insert
        return ProductInfo(
          userId: userId,
          sourceUrl: (data['source_url'] as String?) ?? url.trim(),
          brand: data['brand'] as String?,
          productName: (data['product_name'] as String?) ?? 'Manual Entry Required',
          category: ProductCategory.fromString(data['category'] as String?),
          availableSizes: (data['available_sizes'] as List<dynamic>? ?? [])
              .map((e) => e.toString())
              .toList(),
          sizeChart: chartList,
          extractionStatus: (data['extraction_status'] as String?) ?? 'blocked',
          extractionNotes: data['extraction_notes'] as String?,
          robotsAllowed: data['robots_allowed'] as bool?,
        );
      }
    } catch (_) {
      // Fall through to client-side robots-respecting parser only when Edge Function is unavailable
    }

    return _fallbackDirectFetchAndPersist(
      userId: userId,
      url: url.trim(),
      categoryHint: categoryHint,
    );
  }

  Future<ProductInfo> _fallbackDirectFetchAndPersist({
    required String userId,
    required String url,
    required ProductCategory categoryHint,
  }) async {
    final uri = Uri.parse(url);
    final robotsUri = Uri(scheme: uri.scheme, host: uri.host, port: uri.port, path: '/robots.txt');

    try {
      final robotsRes = await _http.get(
        robotsUri,
        headers: {'User-Agent': 'FitMeAI-ProductAnalyzer/1.0'},
      ).timeout(const Duration(seconds: 5));

      if (robotsRes.statusCode == 200 &&
          !_parser.isPathAllowedByRobotsTxt(robotsRes.body, uri.path)) {
        return ProductInfo(
          userId: userId,
          sourceUrl: url,
          brand: uri.host.replaceFirst(RegExp(r'^www\.'), '').split('.').first,
          productName: 'Manual Entry Required',
          category: categoryHint,
          extractionStatus: 'blocked',
          robotsAllowed: false,
          extractionNotes:
              'This website disallows automated retrieval in robots.txt. Please enter the size chart manually.',
        );
      }

      final pageRes = await _http.get(
        uri,
        headers: {
          'User-Agent': 'FitMeAI-ProductAnalyzer/1.0 (Consumer Fit Assistant)',
          'Accept': 'text/html,application/xhtml+xml',
        },
      ).timeout(const Duration(seconds: 10));

      if (pageRes.statusCode == 403 || pageRes.statusCode == 429 || pageRes.statusCode == 401) {
        return ProductInfo(
          userId: userId,
          sourceUrl: url,
          brand: uri.host.replaceFirst(RegExp(r'^www\.'), '').split('.').first,
          productName: 'Manual Entry Required',
          category: categoryHint,
          extractionStatus: 'blocked',
          robotsAllowed: true,
          extractionNotes:
              'Store returned HTTP ${pageRes.statusCode}. Use Manual Size Chart Input to get a fit recommendation.',
        );
      }

      if (pageRes.statusCode < 200 || pageRes.statusCode >= 300) {
        return ProductInfo(
          userId: userId,
          sourceUrl: url,
          brand: uri.host.replaceFirst(RegExp(r'^www\.'), '').split('.').first,
          productName: 'Page Unavailable',
          category: categoryHint,
          extractionStatus: 'blocked',
          robotsAllowed: true,
          extractionNotes:
              'Could not load product page (HTTP ${pageRes.statusCode}). You can enter the size chart manually.',
        );
      }

      if (_parser.isBotProtectedHtml(pageRes.body)) {
        return ProductInfo(
          userId: userId,
          sourceUrl: url,
          brand: uri.host.replaceFirst(RegExp(r'^www\.'), '').split('.').first,
          productName: 'Manual Entry Required',
          category: categoryHint,
          extractionStatus: 'blocked',
          robotsAllowed: true,
          extractionNotes:
              'This page is protected by anti-bot verification. FitMeAI never bypasses security gates — please enter the size chart manually.',
        );
      }

      final parsed = _parser.parseHtml(
        sourceUrl: url,
        html: pageRes.body,
        categoryHint: categoryHint,
      );
      return saveManualOrEditedProduct(userId: userId, product: parsed);
    } catch (e) {
      return ProductInfo(
        userId: userId,
        sourceUrl: url,
        brand: uri.host.replaceFirst(RegExp(r'^www\.'), '').split('.').first,
        productName: 'Manual Entry Required',
        category: categoryHint,
        extractionStatus: 'blocked',
        extractionNotes:
            'Could not retrieve page ($e). Enter the product details and size chart manually.',
      );
    }
  }

  /// Saves a manually entered or updated product + size chart rows into Supabase.
  Future<ProductInfo> saveManualOrEditedProduct({
    required String userId,
    required ProductInfo product,
  }) async {
    final client = SupabaseGateway.client;
    Map<String, dynamic> savedProductRow;

    if (product.id != null) {
      savedProductRow = await client
          .from('products')
          .update({
            'brand': product.brand,
            'product_name': product.productName,
            'category': product.category.dbValue,
            'image_url': product.imageUrl,
            'fabric_composition':
                product.fabricComposition.map((e) => e.toJson()).toList(),
            'fabric_stretch': product.fabricStretch.dbValue,
            'cut_fit': product.cutFit.dbValue,
            'available_sizes': product.sizeChart.map((r) => r.sizeLabel).toList(),
            'extraction_status': product.sizeChart.isNotEmpty
                ? 'complete'
                : product.extractionStatus,
            'extraction_notes': product.extractionNotes,
          })
          .eq('id', product.id!)
          .eq('user_id', userId)
          .select()
          .single();

      await client
          .from('product_size_charts')
          .delete()
          .eq('product_id', product.id!)
          .eq('user_id', userId);
    } else {
      savedProductRow = await client
          .from('products')
          .insert(product.toInsertJson(userId))
          .select()
          .single();
    }

    final productId = savedProductRow['id'] as String;
    final insertedRows = <ProductSizeChartRow>[];

    if (product.sizeChart.isNotEmpty) {
      final rowsPayload = product.sizeChart.asMap().entries.map((entry) {
        return entry.value.toJson(
          productIdOverride: productId,
          userId: userId,
        )..['size_order'] = entry.key;
      }).toList();

      final chartRes = await client
          .from('product_size_charts')
          .insert(rowsPayload)
          .select();

      for (final r in (chartRes as List<dynamic>).cast<Map<String, dynamic>>()) {
        insertedRows.add(ProductSizeChartRow.fromJson(r));
      }
    }

    return ProductInfo.fromJson(savedProductRow, sizeChart: insertedRows);
  }
}
