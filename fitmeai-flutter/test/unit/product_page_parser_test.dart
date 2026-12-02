import 'package:fitmeai/data/models/product_info.dart';
import 'package:fitmeai/domain/product_page_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = ProductPageParser();

  group('ProductPageParser', () {
    test('respects robots.txt Disallow rules', () {
      const robots = '''
User-agent: *
Disallow: /private/
Disallow: /products/blocked-item
''';
      expect(parser.isPathAllowedByRobotsTxt(robots, '/products/midi-dress'), isTrue);
      expect(parser.isPathAllowedByRobotsTxt(robots, '/products/blocked-item'), isFalse);
    });

    test('detects CAPTCHA or anti-bot pages without bypassing', () {
      expect(
        parser.isBotProtectedHtml('<html><body>Please verify you are human</body></html>'),
        isTrue,
      );
      expect(
        parser.isBotProtectedHtml('<html><body><h1>Wrap Dress</h1></body></html>'),
        isFalse,
      );
    });

    test('extracts JSON-LD metadata, fabric stretch, cut, and HTML size table', () {
      const html = '''
<!doctype html>
<html>
<head>
  <title>Satin Slip Midi Dress</title>
  <meta property="og:site_name" content="LuxeBrand" />
  <script type="application/ld+json">
  {
    "@type": "Product",
    "name": "Satin Slip Midi Dress",
    "brand": {"@type": "Brand", "name": "LuxeBrand"},
    "image": "https://cdn.example.com/slip-dress.jpg"
  }
  </script>
</head>
<body>
  <p>Tailored slip dress made from 95% Viscose, 5% Elastane with medium stretch.</p>
  <table>
    <tr><th>Size</th><th>Bust (in)</th><th>Waist (in)</th><th>Hips (in)</th></tr>
    <tr><td>XS</td><td>32-33</td><td>25-26</td><td>35-36</td></tr>
    <tr><td>S</td><td>34-35</td><td>27-28</td><td>37-38</td></tr>
    <tr><td>M</td><td>36-37</td><td>29-30</td><td>39-40</td></tr>
  </table>
</body>
</html>
''';

      final info = parser.parseHtml(
        sourceUrl: 'https://www.luxebrand.com/products/satin-slip-midi-dress',
        html: html,
        categoryHint: ProductCategory.top,
      );

      expect(info.brand, 'LuxeBrand');
      expect(info.productName, 'Satin Slip Midi Dress');
      expect(info.category, ProductCategory.dress);
      expect(info.fabricStretch, FabricStretch.medium);
      expect(info.cutFit, CutFit.tailored);
      expect(info.fabricComposition.length, 2);
      expect(info.sizeChart.length, 3);
      expect(info.sizeChart[1].sizeLabel, 'S');
      expect(info.sizeChart[1].bustMinCm, closeTo(86.4, 0.2));
      expect(info.extractionStatus, 'complete');
    });
  });
}
