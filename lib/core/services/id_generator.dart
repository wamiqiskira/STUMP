import 'package:uuid/uuid.dart';

/// Offline-safe identifier generators for entities, patients, and cases.
class IdGenerator {
  IdGenerator({Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final Uuid _uuid;

  /// Generates a random RFC 4122 UUIDv4 string.
  String newUuid() => _uuid.v4();

  /// Formats a human-readable patient registration number.
  ///
  /// Example: `PO-2026-000001`
  String formatPatientNumber({required int year, required int sequence}) {
    if (sequence < 1) {
      throw ArgumentError.value(sequence, 'sequence', 'Must be >= 1');
    }
    final String padded = sequence.toString().padLeft(6, '0');
    return 'PO-$year-$padded';
  }

  /// Formats a human-readable clinical case / job number for a patient.
  ///
  /// Example: `PO-2026-000001-01`
  String formatJobNumber({
    required String patientNumber,
    required int caseSequence,
  }) {
    if (patientNumber.trim().isEmpty) {
      throw ArgumentError.value(
        patientNumber,
        'patientNumber',
        'Must not be empty',
      );
    }
    if (caseSequence < 1) {
      throw ArgumentError.value(caseSequence, 'caseSequence', 'Must be >= 1');
    }
    final String padded = caseSequence.toString().padLeft(2, '0');
    return '${patientNumber.trim()}-$padded';
  }
}
