import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/database/daos/patients_dao.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/features/patients/data/patient_repository.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';

void main() {
  late AppDatabase db;
  late PatientRepository repo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
    repo = DriftPatientRepository(db.patientsDao);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'creates patients atomically with sequential IDs, consents, audit log, and sync op',
    () async {
      final Patient p1 = await repo.createPatient(
        PatientFormData(
          fullName: 'Meera Synthetic',
          registrationDate: DateTime(2026, 6, 1),
          mobileNumber: '9800000001',
          allergies: 'Latex',
          dataProcessingConsent: true,
          photographyConsent: true,
          aiProcessingConsent: false,
        ),
      );

      final Patient p2 = await repo.createPatient(
        PatientFormData(
          fullName: 'Incomplete Synthetic',
          registrationDate: DateTime(2026, 6, 2),
        ),
      );

      expect(p1.patientNumber, 'PO-2026-000001');
      expect(p2.patientNumber, 'PO-2026-000002');
      expect(p1.revision, 1);

      final List<PatientConsent> consents =
          await repo.watchPatientConsents(p1.id).first;
      expect(consents.length, 3);
      expect(
        consents.singleWhere((c) => c.consentType == 'data_processing').granted,
        isTrue,
      );
      expect(
        consents.singleWhere((c) => c.consentType == 'photography').granted,
        isTrue,
      );
      expect(
        consents.singleWhere((c) => c.consentType == 'ai_processing').granted,
        isFalse,
      );

      final List<AuditLog> logs = await repo.watchPatientAuditLogs(p1.id).first;
      expect(logs.length, 1);
      expect(logs.single.action, 'create');

      final int pendingOps = await db.dashboardDao
          .watchSyncSummary()
          .first
          .then((s) => s.pendingCount);
      expect(pendingOps, 2);
    },
  );

  test(
    'updates patient with revision bump, immutable patientNumber, consent update, and audit diff',
    () async {
      final Patient created = await repo.createPatient(
        PatientFormData(
          fullName: 'Ravi Synthetic',
          registrationDate: DateTime(2026, 6, 1),
          occupation: 'Clerk',
          dataProcessingConsent: false,
        ),
      );

      final Patient updated = await repo.updatePatient(
        patientId: created.id,
        data: PatientFormData(
          fullName: 'Ravi Synthetic',
          registrationDate: DateTime(2026, 6, 1),
          occupation: 'Teacher',
          allergies: 'Silicone liner',
          dataProcessingConsent: true,
        ),
      );

      expect(updated.patientNumber, created.patientNumber);
      expect(updated.revision, 2);
      expect(updated.occupation, 'Teacher');
      expect(updated.allergies, 'Silicone liner');

      final List<AuditLog> logs =
          await repo.watchPatientAuditLogs(created.id).first;
      expect(logs.length, 2);
      expect(logs.first.action, 'update');
      expect(logs.first.summary, contains('occupation'));
      expect(logs.first.summary, contains('allergies'));
      expect(logs.first.summary, contains('data processing consent'));

      final List<PatientConsent> consents =
          await repo.watchPatientConsents(created.id).first;
      expect(
        consents.singleWhere((c) => c.consentType == 'data_processing').granted,
        isTrue,
      );
    },
  );

  test(
    'searches by name, patient ID, mobile, and linked case jobNumber; filters & sorts accurately',
    () async {
      final Patient alpha = await repo.createPatient(
        PatientFormData(
          fullName: 'Alpha Synthetic',
          registrationDate: DateTime(2026, 5, 1),
          dateOfBirth: DateTime(1990, 1, 1),
          mobileNumber: '9111111111',
          allergies: 'Adhesive',
          dataProcessingConsent: true,
        ),
      );
      final Patient beta = await repo.createPatient(
        PatientFormData(
          fullName: 'Beta Synthetic',
          registrationDate: DateTime(2026, 5, 2),
          dataProcessingConsent: false,
        ),
      );

      await db
          .into(db.cases)
          .insert(
            CasesCompanion.insert(
              id: 'case-alpha-1',
              clinicId: PatientWorkspaceDefaults.defaultClinicId,
              patientId: alpha.id,
              jobNumber: '${alpha.patientNumber}-01',
              domain: 'prosthetics',
              anatomicalRegion: 'lower_limb',
              laterality: 'right',
              status: const Value<String>('assessment'),
            ),
          );

      // Search by linked job number.
      final jobHits =
          await repo.watchPatients(query: '${alpha.patientNumber}-01').first;
      expect(jobHits.map((e) => e.patient.id), <String>[alpha.id]);

      // Search by mobile number.
      final phoneHits = await repo.watchPatients(query: '911111').first;
      expect(phoneHits.map((e) => e.patient.id), <String>[alpha.id]);

      // Filters.
      expect(
        (await repo.watchPatients(filter: PatientFilter.activeCases).first).map(
          (e) => e.patient.id,
        ),
        <String>[alpha.id],
      );
      expect(
        (await repo.watchPatients(filter: PatientFilter.allergiesNoted).first)
            .map((e) => e.patient.id),
        <String>[alpha.id],
      );
      expect(
        (await repo
                .watchPatients(filter: PatientFilter.incompleteProfile)
                .first)
            .map((e) => e.patient.id),
        <String>[beta.id],
      );
      expect(
        (await repo
                .watchPatients(filter: PatientFilter.missingDataConsent)
                .first)
            .map((e) => e.patient.id),
        <String>[beta.id],
      );

      // Sort by name ascending.
      final sortedAsc =
          await repo.watchPatients(sort: PatientSort.nameAsc).first;
      expect(sortedAsc.map((e) => e.patient.fullName).toList(), <String>[
        'Alpha Synthetic',
        'Beta Synthetic',
      ]);

      // Sort by patientNumber descending.
      final sortedIdDesc =
          await repo.watchPatients(sort: PatientSort.patientNumberDesc).first;
      expect(sortedIdDesc.first.patient.id, beta.id);
    },
  );

  test(
    'soft-deleting archives patient from directory without reusing patient number',
    () async {
      final Patient first = await repo.createPatient(
        PatientFormData(
          fullName: 'Archived Synthetic',
          registrationDate: DateTime(2026, 7, 1),
        ),
      );
      expect(first.patientNumber, 'PO-2026-000001');

      await repo.archivePatient(
        patientId: first.id,
        reason: 'Duplicate test entry',
      );

      final List<PatientListItem> listed = await repo.watchPatients().first;
      expect(listed, isEmpty);

      final Patient second = await repo.createPatient(
        PatientFormData(
          fullName: 'Fresh Synthetic',
          registrationDate: DateTime(2026, 7, 2),
        ),
      );
      expect(second.patientNumber, 'PO-2026-000002');
    },
  );
}
