import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/core/utilities/age_calculator.dart';

void main() {
  group('AgeCalculator', () {
    final DateTime ref = DateTime(2026, 12, 25);

    test('calculates adult age correctly before and after birthday', () {
      expect(
        AgeCalculator.calculate(DateTime(1992, 12, 25), asOf: ref),
        '34 yrs',
      );
      expect(
        AgeCalculator.calculate(DateTime(1992, 12, 26), asOf: ref),
        '33 yrs',
      );
      expect(AgeCalculator.calculate(DateTime(2025, 1, 1), asOf: ref), '1 yr');
    });

    test('calculates infant age in months and newborn < 1 mo', () {
      expect(
        AgeCalculator.calculate(DateTime(2026, 4, 25), asOf: ref),
        '8 mos',
      );
      expect(
        AgeCalculator.calculate(DateTime(2026, 11, 25), asOf: ref),
        '1 mo',
      );
      expect(
        AgeCalculator.calculate(DateTime(2026, 12, 10), asOf: ref),
        '< 1 mo',
      );
    });

    test('handles leap-year DOB, null DOB, and future DOB safely', () {
      expect(
        AgeCalculator.calculate(DateTime(2000, 2, 29), asOf: ref),
        '26 yrs',
      );
      expect(AgeCalculator.calculate(null, asOf: ref), isNull);
      expect(AgeCalculator.calculate(DateTime(2027, 1, 1), asOf: ref), isNull);
    });

    test('computes BMI when height and weight are positive', () {
      final double? bmi = AgeCalculator.calculateBmi(
        heightCm: 170,
        weightKg: 68,
      );
      expect(bmi, closeTo(23.53, 0.01));
      expect(AgeCalculator.calculateBmi(heightCm: 0, weightKg: 68), isNull);
      expect(AgeCalculator.calculateBmi(heightCm: 170, weightKg: null), isNull);
    });
  });
}
