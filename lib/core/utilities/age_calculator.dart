/// Pure clinical age and BMI calculations (zero Flutter dependencies).
class AgeCalculator {
  AgeCalculator._();

  /// Returns whole completed years between [dob] and [asOf], or `null` when
  /// [dob] is omitted or in the future.
  static int? ageInYears(DateTime? dob, {DateTime? asOf}) {
    if (dob == null) return null;
    final DateTime reference = asOf ?? DateTime.now();
    if (dob.isAfter(reference)) return null;

    int years = reference.year - dob.year;
    final bool beforeBirthday =
        reference.month < dob.month ||
        (reference.month == dob.month && reference.day < dob.day);
    if (beforeBirthday) {
      years--;
    }
    return years < 0 ? 0 : years;
  }

  /// Returns a concise human-readable age label (`34 yrs`, `8 mos`, `< 1 mo`).
  static String? calculate(DateTime? dob, {DateTime? asOf}) {
    if (dob == null) return null;
    final DateTime reference = asOf ?? DateTime.now();
    if (dob.isAfter(reference)) return null;

    final int years = ageInYears(dob, asOf: reference) ?? 0;
    if (years >= 1) {
      return years == 1 ? '1 yr' : '$years yrs';
    }

    int months =
        (reference.year - dob.year) * 12 + (reference.month - dob.month);
    if (reference.day < dob.day) {
      months--;
    }
    if (months <= 0) {
      return '< 1 mo';
    }
    return months == 1 ? '1 mo' : '$months mos';
  }

  /// Computes body mass index (kg/m²) when both height and weight are positive.
  static double? calculateBmi({double? heightCm, double? weightKg}) {
    if (heightCm == null || weightKg == null) return null;
    if (heightCm <= 0 || weightKg <= 0) return null;
    final double heightM = heightCm / 100.0;
    return weightKg / (heightM * heightM);
  }
}
