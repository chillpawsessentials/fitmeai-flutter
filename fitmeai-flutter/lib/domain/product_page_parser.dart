import 'dart:convert';
import '../core/utils/unit_converter.dart';
import '../data/models/product_info.dart';

/// Pure-Dart parser for robots.txt rules and product HTML pages (JSON-LD,
/// OpenGraph metadata, fabric composition, stretch, cut, and HTML size tables).
/// Strictly respects robots.txt and never fabricates unavailable attributes.
class ProductPageParser {
  const ProductPageParser();

  bool isPathAllowedByRobotsTxt(String robotsTxt, String path) {
    final lines = robotsTxt.split(RegExp(r'\r?\n'));
    var inRelevantAgent = false;
    for (final rawLine in lines) {
      final line = rawLine.split('#').first.trim();
      if (line.isEmpty) continue;
      final lower = line.toLowerCase();
      if (lower.startsWith('user-agent:')) {
        final agent = lower.substring('user-agent:'.length).trim();
        inRelevantAgent = agent == '*' || agent.contains('fitmeai');
      } else if (inRelevantAgent && lower.startsWith('disallow:')) {
        final rule = line.substring('disallow:'.length).trim();
        if (rule == '/' || (rule.isNotEmpty && path.startsWith(rule))) {
          return false;
        }
      }
    }
    return true;
  }

  bool isBotProtectedHtml(String html) {
    final lower = html.toLowerCase();
    return RegExp(
      r'cf-browser-verification|verify you are human|g-recaptcha|hcaptcha|turnstile|access denied',
    ).hasMatch(lower);
  }

  ProductInfo parseHtml({
    required String sourceUrl,
    required String html,
    required ProductCategory categoryHint,
  }) {
    final uri = Uri.tryParse(sourceUrl);
    final fallbackBrand =
        uri != null ? uri.host.replaceFirst(RegExp(r'^www\.'), '').split('.').first : null;

    Map<String, dynamic>? jsonLdProduct;
    final ldRegex = RegExp(
      r'<script[^>]+type=["\x27]application/ld\+json["\x27][^>]*>([\s\S]*?)</script>',
      caseSensitive: false,
    );
    for (final m in ldRegex.allMatches(html)) {
      try {
        final decoded = jsonDecode((m.group(1) ?? '').trim());
        final items = decoded is List ? decoded : [decoded];
        for (final item in items) {
          if (item is Map<String, dynamic> &&
              (item['@type']?.toString().toLowerCase().contains('product') ?? false)) {
            jsonLdProduct = item;
            break;
          }
        }
        if (jsonLdProduct != null) break;
      } catch (_) {
        // Ignore malformed JSON-LD blocks
      }
    }

    final titleMatch = RegExp(r'<title[^>]*>([\s\S]*?)</title>', caseSensitive: false)
        .firstMatch(html);
    final ogTitle = _extractMeta(html, 'og:title');
    final productName = _nonEmpty(jsonLdProduct?['name']?.toString()) ??
        _nonEmpty(ogTitle) ??
        _nonEmpty(titleMatch?.group(1)) ??
        'Untitled Garment';

    String? brand;
    final ldBrand = jsonLdProduct?['brand'];
    if (ldBrand is String) {
      brand = _nonEmpty(ldBrand);
    } else if (ldBrand is Map<String, dynamic>) {
      brand = _nonEmpty(ldBrand['name']?.toString());
    }
    brand ??= _nonEmpty(_extractMeta(html, 'og:site_name')) ?? fallbackBrand;

    String? imageUrl = _nonEmpty(_extractMeta(html, 'og:image'));
    final ldImage = jsonLdProduct?['image'];
    if (imageUrl == null && ldImage is String) {
      imageUrl = _nonEmpty(ldImage);
    } else if (imageUrl == null && ldImage is List && ldImage.isNotEmpty) {
      imageUrl = _nonEmpty(ldImage.first.toString());
    }

    final plainText = _decodeHtml(
      html.replaceAll(
        RegExp(r'<script[\s\S]*?</script>|<style[\s\S]*?</style>|<[^>]+>',
            caseSensitive: false),
        ' ',
      ),
    );

    final category = _detectCategory('$productName ${plainText.substring(0, plainText.length.clamp(0, 3000))}', categoryHint);
    final composition = extractFabricComposition(plainText);
    final stretch = detectStretch(plainText, composition);
    final cutFit = detectCutFit(plainText);
    final sizeChart = parseSizeTables(html);
    final sizes = sizeChart.map((r) => r.sizeLabel).toList();

    final status = sizeChart.isNotEmpty ? 'complete' : 'partial';
    final notes = sizeChart.isNotEmpty
        ? 'Extracted ${sizeChart.length} size chart rows from product page.'
        : 'Retrieved product metadata, but no structured size chart table was found in the HTML. Add the size chart manually for fit scoring.';

    return ProductInfo(
      sourceUrl: sourceUrl,
      canonicalUrl: sourceUrl,
      brand: brand,
      productName: _decodeHtml(productName),
      category: category,
      imageUrl: imageUrl,
      fabricComposition: composition,
      fabricStretch: stretch,
      cutFit: cutFit,
      availableSizes: sizes,
      sizeChart: sizeChart,
      extractionStatus: status,
      extractionNotes: notes,
      robotsAllowed: true,
    );
  }

  List<FabricComponent> extractFabricComposition(String text) {
    const known = {
      'elastane',
      'spandex',
      'lycra',
      'cotton',
      'polyester',
      'viscose',
      'rayon',
      'modal',
      'silk',
      'linen',
      'wool',
      'cashmere',
      'nylon',
      'polyamide',
      'tencel',
      'lyocell',
    };
    final result = <FabricComponent>[];
    final seen = <String>{};
    final regex = RegExp(r'(\d{1,3})\s*%\s*([a-zA-Z]+)');
    for (final m in regex.allMatches(text)) {
      final pct = int.tryParse(m.group(1) ?? '');
      final mat = (m.group(2) ?? '').toLowerCase();
      if (pct != null && pct > 0 && pct <= 100 && known.contains(mat) && seen.add(mat)) {
        result.add(FabricComponent(material: mat, percentage: pct));
      }
    }
    return result;
  }

  FabricStretch detectStretch(String text, List<FabricComponent> composition) {
    for (final c in composition) {
      if (c.material == 'elastane' || c.material == 'spandex' || c.material == 'lycra') {
        final pct = c.percentage ?? 0;
        if (pct >= 8) return FabricStretch.high;
        if (pct >= 3) return FabricStretch.medium;
        return FabricStretch.low;
      }
    }
    if (RegExp(r'\b(high stretch|4-way stretch|super stretch)\b', caseSensitive: false)
        .hasMatch(text)) {
      return FabricStretch.high;
    }
    if (RegExp(r'\b(slight stretch|stretch blend|subtle stretch)\b', caseSensitive: false)
        .hasMatch(text)) {
      return FabricStretch.low;
    }
    if (RegExp(r'\b(non-stretch|no stretch|100%\s*silk|100%\s*cotton|100%\s*linen)\b',
            caseSensitive: false)
        .hasMatch(text)) {
      return FabricStretch.none;
    }
    return FabricStretch.unknown;
  }

  CutFit detectCutFit(String text) {
    final lower = text.toLowerCase();
    if (RegExp(r'\b(oversized|boyfriend fit|boxy fit)\b').hasMatch(lower)) {
      return CutFit.oversized;
    }
    if (RegExp(r'\b(relaxed fit|loose fit|flowy|draped)\b').hasMatch(lower)) {
      return CutFit.relaxed;
    }
    if (RegExp(r'\b(slim fit|bodycon|fitted|form-fitting)\b').hasMatch(lower)) {
      return CutFit.slim;
    }
    if (RegExp(r'\b(tailored|structured|sheath)\b').hasMatch(lower)) {
      return CutFit.tailored;
    }
    if (RegExp(r'\b(regular fit|classic fit|standard fit)\b').hasMatch(lower)) {
      return CutFit.regular;
    }
    return CutFit.unknown;
  }

  List<ProductSizeChartRow> parseSizeTables(String html) {
    final tableRegex = RegExp(r'<table[\s\S]*?</table>', caseSensitive: false);
    final rows = <ProductSizeChartRow>[];

    for (final tableMatch in tableRegex.allMatches(html)) {
      final tableHtml = tableMatch.group(0) ?? '';
      if (!RegExp(r'(bust|chest|waist|hip)', caseSensitive: false).hasMatch(tableHtml)) {
        continue;
      }
      final usesCm = RegExp(r'\bcm\b|centimeter', caseSensitive: false).hasMatch(tableHtml);
      final isGarmentFlat = RegExp(r'garment', caseSensitive: false).hasMatch(tableHtml);
      final trMatches = RegExp(r'<tr[\s\S]*?</tr>', caseSensitive: false)
          .allMatches(tableHtml)
          .toList();
      if (trMatches.length < 2) continue;

      List<String> parseCells(String tr) {
        return RegExp(r'<t[hd][^>]*>([\s\S]*?)</t[hd]>', caseSensitive: false)
            .allMatches(tr)
            .map((m) => _decodeHtml((m.group(1) ?? '').replaceAll(RegExp(r'<[^>]+>'), ' ')))
            .toList();
      }

      final headers = parseCells(trMatches.first.group(0) ?? '').map((h) => h.toLowerCase()).toList();
      final sizeIdx = headers.indexWhere((h) => RegExp(r'size|us|uk|eu').hasMatch(h));
      final bustIdx = headers.indexWhere((h) => RegExp(r'bust|chest').hasMatch(h));
      final waistIdx = headers.indexWhere((h) => h.contains('waist'));
      final hipsIdx = headers.indexWhere((h) => h.contains('hip'));
      final shoulderIdx = headers.indexWhere((h) => h.contains('shoulder'));
      final lengthIdx = headers.indexWhere((h) => h.contains('length'));

      if (sizeIdx < 0 || (bustIdx < 0 && waistIdx < 0 && hipsIdx < 0)) continue;

      (double?, double?) parseRange(String? raw) {
        if (raw == null || raw.isEmpty) return (null, null);
        final nums = RegExp(r'\d+(?:\.\d+)?')
            .allMatches(raw)
            .map((m) => double.tryParse(m.group(0) ?? ''))
            .whereType<double>()
            .where((n) => n > 5 && n < 250)
            .toList();
        if (nums.isEmpty) return (null, null);
        double toCm(double v) => usesCm ? double.parse(v.toStringAsFixed(1)) : UnitConverter.inchesToCm(v);
        if (nums.length == 1) {
          final v = toCm(nums.first);
          return (v, v);
        }
        final low = nums.reduce((a, b) => a < b ? a : b);
        final high = nums.reduce((a, b) => a > b ? a : b);
        return (toCm(low), toCm(high));
      }

      for (var i = 1; i < trMatches.length; i++) {
        final cells = parseCells(trMatches[i].group(0) ?? '');
        if (sizeIdx >= cells.length) continue;
        final sizeLabel = cells[sizeIdx].trim();
        if (sizeLabel.isEmpty || sizeLabel.length > 16) continue;

        final (bMin, bMax) = parseRange(bustIdx >= 0 && bustIdx < cells.length ? cells[bustIdx] : null);
        final (wMin, wMax) = parseRange(waistIdx >= 0 && waistIdx < cells.length ? cells[waistIdx] : null);
        final (hMin, hMax) = parseRange(hipsIdx >= 0 && hipsIdx < cells.length ? cells[hipsIdx] : null);
        final (sVal, _) = parseRange(shoulderIdx >= 0 && shoulderIdx < cells.length ? cells[shoulderIdx] : null);
        final (lVal, _) = parseRange(lengthIdx >= 0 && lengthIdx < cells.length ? cells[lengthIdx] : null);

        if (bMin != null || wMin != null || hMin != null) {
          rows.add(
            ProductSizeChartRow(
              sizeLabel: sizeLabel.toUpperCase(),
              sizeOrder: rows.length,
              measurementBasis: isGarmentFlat ? 'garment_flat' : 'body_chart',
              bustMinCm: bMin,
              bustMaxCm: bMax,
              waistMinCm: wMin,
              waistMaxCm: wMax,
              hipsMinCm: hMin,
              hipsMaxCm: hMax,
              shoulderCm: sVal,
              garmentLengthCm: lVal,
              source: 'extracted',
            ),
          );
        }
      }
      if (rows.isNotEmpty) break;
    }

    return rows;
  }

  ProductCategory _detectCategory(String text, ProductCategory fallback) {
    final lower = text.toLowerCase();
    if (RegExp(r'\b(dress|gown|sundress|maxi dress|midi dress|mini dress|wrap dress|shirtdress)\b')
        .hasMatch(lower)) {
      return ProductCategory.dress;
    }
    if (RegExp(r'\b(blouse|top|shirt|camisole|cami|tee|t-shirt|sweater|cardigan|bodysuit|tank|tunic)\b')
        .hasMatch(lower)) {
      return ProductCategory.top;
    }
    return fallback;
  }

  String? _extractMeta(String html, String key) {
    final regex = RegExp(
      '<meta[^>]+(?:property|name)=["\x27]$key["\x27][^>]+content=["\x27]([^"\x27]+)["\x27][^>]*>|'
      '<meta[^>]+content=["\x27]([^"\x27]+)["\x27][^>]+(?:property|name)=["\x27]$key["\x27][^>]*>',
      caseSensitive: false,
    );
    final m = regex.firstMatch(html);
    if (m == null) return null;
    return _decodeHtml(m.group(1) ?? m.group(2) ?? '');
  }

  String? _nonEmpty(String? v) {
    if (v == null) return null;
    final t = _decodeHtml(v);
    return t.isEmpty ? null : t;
  }

  String _decodeHtml(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
