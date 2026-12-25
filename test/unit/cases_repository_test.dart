import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/core/constants/clinical_constants.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/features/cases/data/case_repository.dart';
import 'package:po_clinical_studio/features/cases/domain/case_form_data.dart';
import 'package:po_clinical_studio/features/patients/data/patient_repository.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';

void main() {
  late AppDatabase db;
  late PatientRepository patientRepo;
  late CaseRepository caseRepo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
    patientRepo = DriftPatientRepository(db.patientsDao);
    caseRepo = DriftCaseRepository(db.casesDao);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'seeds complete P&O device catalog idempotently (11 categories, 91 devices)',
    () async {
      // Call a second time to verify idempotency.
      await db.casesDao.ensureDeviceCatalogSeeded();

      final cats = await caseRepo.watchCategories(includeInactive: true).first;
      final devs = await caseRepo.watchDevices(includeInactive: true).first;

      expect(cats.length, 11);
      expect(devs.length, 91);
      expect(cats.where((c) => c.domain == 'prosthetics').length, 2);
      expect(cats.where((c) => c.domain == 'orthotics').length, 9);
    },
  );

  test(
    'creates multiple independent cases per patient and preserves device snapshot on catalog edit',
    () async {
      final Patient patient = await patientRepo.createPatient(
        PatientFormData(
          fullName: 'Vikram Synthetic',
          registrationDate: DateTime(2026, 8, 1),
        ),
      );

      final Case bkCase = await caseRepo.createCase(
        CaseFormData(
          patientId: patient.id,
          domain: 'prosthetics',
          anatomicalRegion: 'lower_limb',
          deviceId: 'dev-pros-ll-bk',
          laterality: 'right',
          designAttributes: const <String, String>{
            'socket_type': 'PTB',
            'suspension_type': 'Pin / shuttle lock',
            'foot_type': 'Dynamic response / ESR',
          },
          diagnosis: 'Traumatic transtibial amputation',
        ),
      );

      final Case afoCase = await caseRepo.createCase(
        CaseFormData(
          patientId: patient.id,
          domain: 'orthotics',
          anatomicalRegion: 'lower_limb',
          deviceId: 'dev-orth-fa-solid-afo',
          laterality: 'left',
          diagnosis: 'Foot drop',
        ),
      );

      expect(bkCase.jobNumber, '${patient.patientNumber}-01');
      expect(afoCase.jobNumber, '${patient.patientNumber}-02');
      expect(bkCase.deviceNameSnapshot, 'Transtibial / Below knee (BK)');
      expect(afoCase.deviceNameSnapshot, 'Solid AFO');
      expect(bkCase.designJson, contains('"socket_type":"PTB"'));

      // Edit & deactivate BK device in library; existing case snapshot stays intact.
      await caseRepo.updateDevice(
        deviceId: 'dev-pros-ll-bk',
        name: 'Renamed BK Device',
        isActive: false,
      );
      final Case? reloaded = await caseRepo.getCaseById(bkCase.id);
      expect(reloaded?.deviceNameSnapshot, 'Transtibial / Below knee (BK)');
    },
  );

  test(
    'appends immutable status history and updates Dashboard pipeline live',
    () async {
      final Patient patient = await patientRepo.createPatient(
        PatientFormData(
          fullName: 'Sita Synthetic',
          registrationDate: DateTime(2026, 8, 1),
        ),
      );
      final Case c = await caseRepo.createCase(
        CaseFormData(
          patientId: patient.id,
          domain: 'orthotics',
          anatomicalRegion: 'lower_limb',
          deviceId: 'dev-orth-fa-afo',
          laterality: 'bilateral',
        ),
      );

      await caseRepo.transitionCaseStatus(
        caseId: c.id,
        newStatus: CaseStatus.assessment,
        notes: 'Initial evaluation started',
      );
      await caseRepo.transitionCaseStatus(
        caseId: c.id,
        newStatus: CaseStatus.measurementsPending,
        notes: 'Ready for casting measurements',
      );

      final history = await caseRepo.watchCaseHistory(c.id).first;
      expect(history.length, 3); // create + 2 status changes
      expect(history.first.summary, contains('Measurements pending'));
      expect(history[1].summary, contains('Assessment'));
      expect(history.last.action, 'create');

      final metrics = await db.dashboardDao.watchDashboardMetrics().first;
      expect(metrics.pendingMeasurements, 1);
      expect(metrics.activeCases, 1);
    },
  );

  test(
    'supports custom categories/devices, search, and domain/status filtering',
    () async {
      final Patient patient = await patientRepo.createPatient(
        const PatientFormData(fullName: 'Custom Test Patient'),
      );
      final cat = await caseRepo.createCustomCategory(
        domain: 'orthotics',
        anatomicalRegion: 'other',
        name: 'Paediatric custom',
      );
      final dev = await caseRepo.createCustomDevice(
        categoryId: cat.id,
        name: 'Night positioning wedge',
      );
      final Case c = await caseRepo.createCase(
        CaseFormData(
          patientId: patient.id,
          domain: 'orthotics',
          anatomicalRegion: 'other',
          deviceId: dev.id,
          laterality: 'bilateral',
          diagnosis: 'Contracture prevention',
        ),
      );

      final hits = await caseRepo.watchCases(query: 'Contracture').first;
      expect(hits.map((e) => e.clinicalCase.id), <String>[c.id]);
      expect(
        await caseRepo.watchCases(domainFilter: 'prosthetics').first,
        isEmpty,
      );
    },
  );
}
