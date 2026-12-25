import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/core/utilities/unit_converter.dart';

void main() {
  group('UnitConverter', () {
    test('converts cm, mm, and in losslessly', () {
      expect(
        UnitConverter.convert(value: 31.5, fromUnit: 'cm', toUnit: 'mm'),
        315.0,
      );
      expect(
        UnitConverter.convert(value: 315.0, fromUnit: 'mm', toUnit: 'cm'),
        31.5,
      );
      expect(
        UnitConverter.convert(value: 10.0, fromUnit: 'in', toUnit: 'mm'),
        closeTo(254.0, 0.0001),
      );
      expect(
        UnitConverter.convert(value: 254.0, fromUnit: 'mm', toUnit: 'in'),
        closeTo(10.0, 0.0001),
      );
    });

    test('handles degrees and rejects incompatible units', () {
      expect(
        UnitConverter.convert(value: 15.5, fromUnit: 'deg', toUnit: 'deg'),
        15.5,
      );
      expect(
        () => UnitConverter.convert(value: 10, fromUnit: 'cm', toUnit: 'deg'),
        throwsArgumentError,
      );
    });

    test(
      'formats values without silently rounding fractional clinical data',
      () {
        expect(UnitConverter.formatValue(315.0), '315');
        expect(UnitConverter.formatValue(31.5), '31.5');
        expect(UnitConverter.formatValue(12.345), '12.345');
      },
    );
  });
}
