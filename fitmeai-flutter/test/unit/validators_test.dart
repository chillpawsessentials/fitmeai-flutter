import 'package:fitmeai/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Validators', () {
    test('validates email addresses', () {
      expect(Validators.validateEmail(''), isNotNull);
      expect(Validators.validateEmail('not-an-email'), isNotNull);
      expect(Validators.validateEmail('shopper@example.com'), isNull);
    });

    test('enforces password strength', () {
      expect(Validators.validatePassword('short1'), isNotNull);
      expect(Validators.validatePassword('onlyletters'), isNotNull);
      expect(Validators.validatePassword('FitMeAI2026'), isNull);
    });

    test('validates public retail URLs and blocks private hosts', () {
      expect(Validators.validateProductUrl('ftp://example.com'), isNotNull);
      expect(Validators.validateProductUrl('http://localhost:3000'), isNotNull);
      expect(Validators.validateProductUrl('http://192.168.1.10/dress'), isNotNull);
      expect(
        Validators.validateProductUrl('https://www.reformation.com/products/midi-dress'),
        isNull,
      );
    });

    test('validates mandatory height bounds', () {
      expect(Validators.validateHeightCm(null), isNotNull);
      expect(Validators.validateHeightCm(90), isNotNull);
      expect(Validators.validateHeightCm(165), isNull);
    });
  });
}
