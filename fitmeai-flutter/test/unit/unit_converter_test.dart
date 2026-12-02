import 'package:fitmeai/core/utils/unit_converter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UnitConverter', () {
    test('converts inches to cm and back accurately', () {
      final cm = UnitConverter.inchesToCm(36.0);
      expect(cm, closeTo(91.44, 0.01));
      expect(UnitConverter.cmToInches(cm), closeTo(36.0, 0.05));
    });

    test('converts feet and inches to cm and back', () {
      final cm = UnitConverter.feetAndInchesToCm(5, 5.0);
      expect(cm, closeTo(165.1, 0.05));
      final fi = UnitConverter.cmToFeetAndInches(165.1);
      expect(fi.feet, 5);
      expect(fi.inches, closeTo(5.0, 0.1));
    });

    test('converts lbs to kg and formats US vs metric', () {
      final kg = UnitConverter.lbsToKg(140.0);
      expect(kg, closeTo(63.5, 0.05));
      expect(UnitConverter.formatWeight(kg, useUsUnits: true), '140.0 lbs');
      expect(UnitConverter.formatWeight(kg, useUsUnits: false), '63.5 kg');
    });
  });
}
