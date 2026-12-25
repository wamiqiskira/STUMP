import 'package:drift/drift.dart' show QueryRow;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/database/database.dart';

void main() {
  test('creates all 7 idempotent SQLite performance indexes on open', () async {
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    // Trigger database open and beforeOpen index statements.
    await db.customSelect('SELECT 1;').get();

    final List<QueryRow> rows =
        await db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'index' AND name LIKE 'idx_%';",
            )
            .get();
    final Set<String> names =
        rows.map((QueryRow r) => r.read<String>('name')).toSet();

    expect(
      names,
      containsAll(<String>[
        'idx_patients_name',
        'idx_patients_number',
        'idx_cases_patient_updated',
        'idx_cases_status',
        'idx_measurements_case_lat',
        'idx_audit_entity_time',
        'idx_sync_ops_state_time',
      ]),
    );
  });
}
