import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/features/cases/data/case_repository.dart';
import 'package:po_clinical_studio/features/cases/domain/case_form_data.dart';
import 'package:po_clinical_studio/features/patients/data/patient_repository.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';

void main() {
  late AppDatabase db;
  late Patient patient;
  late Case clinicalCase;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
    patient = await DriftPatientRepository(
      db.patientsDao,
    ).createPatient(const PatientFormData(fullName: 'Synthetic Fab Patient'));
    clinicalCase = await DriftCaseRepository(db.casesDao).createCase(
      CaseFormData(
        patientId: patient.id,
        domain: 'prosthetics',
        anatomicalRegion: 'lower_limb',
        laterality: 'right',
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'progresses through complete fabrication & fitting lifecycle preserving every stage record',
    () async {
      final dao = db.fabricationDao;

      final casting = await dao.addCastingAtomic(
        caseId: clinicalCase.id,
        method: 'POP wrap',
        patientPosition: 'Seated knee 90 deg',
        materials: 'Plaster bandage',
        notes: 'Synthetic note',
      );
      expect(casting.method, 'POP wrap');

      final scan = await dao.addScanAtomic(
        caseId: clinicalCase.id,
        fileFormat: 'stl',
        scannerInfo: 'Structured light demo',
        fileSizeBytes: 102400,
        sha256Checksum: 'a' * 64,
      );
      expect(scan.fileFormat, 'stl');

      final d1 = await dao.addDesignAtomic(
        caseId: clinicalCase.id,
        deviceDesign: 'PTB socket',
        material: 'Polypropylene',
      );
      final d2 = await dao.addDesignAtomic(
        caseId: clinicalCase.id,
        deviceDesign: 'TSB liner socket',
        material: 'Carbon laminate',
      );
      expect(d1.designVersion, 1);
      expect(d2.designVersion, 2);

      final fab = await dao.addFabricationAtomic(
        caseId: clinicalCase.id,
        materialsUsed: 'Carbon prepreg',
        qualityChecks: const <String, bool>{'trimlines_checked': true},
        markCompleted: true,
      );
      expect(fab.completedAt, isNotNull);

      final fit = await dao.addFittingAtomic(
        caseId: clinicalCase.id,
        comfortScore: 8,
        pressureAreas: 'None reported',
        approve: true,
      );
      expect(fit.comfortScore, 8);
      expect(fit.approvedAt, isNotNull);

      final delivery = await dao.addDeliveryAtomic(
        caseId: clinicalCase.id,
        deviceSummary: 'BK prosthesis delivered',
        wearingInstructions: 'Gradual build-up schedule',
      );
      expect(delivery.deviceSummary, 'BK prosthesis delivered');

      final fu = await dao.addFollowUpAtomic(
        caseId: clinicalCase.id,
        patientId: patient.id,
        scheduledDate: DateTime.utc(2027, 1, 25),
        observations: '30-day review',
      );
      await dao.completeFollowUpAtomic(
        followUpId: fu.id,
        observations: 'Patient comfortable.',
      );

      final designs =
          await (db.select(db.designRecords)
            ..where((t) => t.caseId.equals(clinicalCase.id))).get();
      expect(designs.length, 2);

      final fuDone =
          await (db.select(db.followUps)
            ..where((t) => t.id.equals(fu.id))).getSingle();
      expect(fuDone.status, 'completed');
    },
  );
}
