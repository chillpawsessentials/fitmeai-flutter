/// Conversion utilities between US customary units (in, ft/in, lbs) and Metric (cm, kg).
class UnitConverter {
  UnitConverter._();

  static const double cmPerInch = 2.54;
  static const double kgPerLb = 0.45359237;

  static double inchesToCm(double inches) =>
      double.parse((inches * cmPerInch).toStringAsFixed(2));

  static double cmToInches(double cm) =>
      double.parse((cm / cmPerInch).toStringAsFixed(2));

  static double feetAndInchesToCm(int feet, double inches) =>
      inchesToCm((feet * 12) + inches);

  static ({int feet, double inches}) cmToFeetAndInches(double cm) {
    final totalInches = cm / cmPerInch;
    var feet = totalInches ~/ 12;
    var inches = double.parse((totalInches - (feet * 12)).toStringAsFixed(1));
    if (inches >= 12.0) {
      feet += 1;
      inches = 0.0;
    }
    return (feet: feet, inches: inches);
  }

  static double lbsToKg(double lbs) =>
      double.parse((lbs * kgPerLb).toStringAsFixed(2));

  static double kgToLbs(double kg) =>
      double.parse((kg / kgPerLb).toStringAsFixed(1));

  static String formatHeight(double cm, {required bool useUsUnits}) {
    if (!useUsUnits) {
      return '${cm.toStringAsFixed(1)} cm';
    }
    final fi = cmToFeetAndInches(cm);
    final inStr = fi.inches == fi.inches.roundToDouble()
        ? fi.inches.toInt().toString()
        : fi.inches.toStringAsFixed(1);
    return "${fi.feet}' $inStr\"";
  }

  static String formatWeight(double kg, {required bool useUsUnits}) {
    if (!useUsUnits) {
      return '${kg.toStringAsFixed(1)} kg';
    }
    return '${kgToLbs(kg).toStringAsFixed(1)} lbs';
  }

  static String formatLength(double cm, {required bool useUsUnits}) {
    if (!useUsUnits) {
      return '${cm.toStringAsFixed(1)} cm';
    }
    return '${cmToInches(cm).toStringAsFixed(1)} in';
  }
}
