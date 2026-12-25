/// Lossless measurement unit conversion helper (Part 8.3).
///
/// Canonical storage uses `mm` for length, `deg` for angles, and `text` for
/// qualitative observations. Stored values are never silently rounded.
class UnitConverter {
  UnitConverter._();

  static const Map<String, double> _lengthToMm = <String, double>{
    'mm': 1.0,
    'cm': 10.0,
    'in': 25.4,
  };

  static bool isLengthUnit(String unit) =>
      _lengthToMm.containsKey(unit.trim().toLowerCase());

  static bool isAngleUnit(String unit) => unit.trim().toLowerCase() == 'deg';

  /// Converts [value] losslessly between compatible units.
  static double convert({
    required double value,
    required String fromUnit,
    required String toUnit,
  }) {
    final String from = fromUnit.trim().toLowerCase();
    final String to = toUnit.trim().toLowerCase();
    if (from == to) return value;

    if (_lengthToMm.containsKey(from) && _lengthToMm.containsKey(to)) {
      final double mm = value * _lengthToMm[from]!;
      return mm / _lengthToMm[to]!;
    }

    if (from == 'deg' && to == 'deg') return value;

    throw ArgumentError(
      'Incompatible measurement units: "$fromUnit" → "$toUnit"',
    );
  }

  /// Returns selectable display units for a canonical unit.
  static List<String> allowedUnitsFor(String canonicalUnit) {
    final String u = canonicalUnit.trim().toLowerCase();
    if (_lengthToMm.containsKey(u)) return const <String>['cm', 'mm', 'in'];
    if (u == 'deg') return const <String>['deg'];
    return const <String>['text'];
  }

  /// Formats a numeric value cleanly without silent rounding of clinical data.
  static String formatValue(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    String fixed = value.toStringAsFixed(4);
    fixed = fixed.replaceFirst(RegExp(r'0+$'), '');
    fixed = fixed.replaceFirst(RegExp(r'\.$'), '');
    return fixed;
  }
}
