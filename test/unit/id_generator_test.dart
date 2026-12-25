import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/core/services/id_generator.dart';

void main() {
  final IdGenerator generator = IdGenerator();

  group('IdGenerator', () {
    test('newUuid returns unique RFC 4122 v4 identifiers', () {
      final String id1 = generator.newUuid();
      final String id2 = generator.newUuid();
      final RegExp uuidV4 = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );

      expect(id1, matches(uuidV4));
      expect(id2, matches(uuidV4));
      expect(id1, isNot(equals(id2)));
    });

    test('formatPatientNumber formats PO-YYYY-NNNNNN correctly', () {
      expect(
        generator.formatPatientNumber(year: 2026, sequence: 1),
        'PO-2026-000001',
      );
      expect(
        generator.formatPatientNumber(year: 2026, sequence: 4231),
        'PO-2026-004231',
      );
      expect(
        () => generator.formatPatientNumber(year: 2026, sequence: 0),
        throwsArgumentError,
      );
    });

    test('formatJobNumber formats PO-YYYY-NNNNNN-NN correctly', () {
      expect(
        generator.formatJobNumber(
          patientNumber: 'PO-2026-000001',
          caseSequence: 1,
        ),
        'PO-2026-000001-01',
      );
      expect(
        generator.formatJobNumber(
          patientNumber: 'PO-2026-000001',
          caseSequence: 12,
        ),
        'PO-2026-000001-12',
      );
      expect(
        () => generator.formatJobNumber(patientNumber: '  ', caseSequence: 1),
        throwsArgumentError,
      );
      expect(
        () => generator.formatJobNumber(
          patientNumber: 'PO-2026-000001',
          caseSequence: 0,
        ),
        throwsArgumentError,
      );
    });
  });
}
