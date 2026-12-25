import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/features/anatomy/data/anatomy_repository.dart';
import 'package:po_clinical_studio/features/anatomy/domain/anatomy_models.dart';
import 'package:po_clinical_studio/features/cases/data/case_repository.dart';
import 'package:po_clinical_studio/features/cases/domain/case_form_data.dart';
import 'package:po_clinical_studio/features/patients/data/patient_repository.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';

void main() {
  late AppDatabase db;
  late DriftAnatomyRepository anatomyRepo;
  late DriftPatientRepository patientRepo;
  late DriftCaseRepository caseRepo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    anatomyRepo = DriftAnatomyRepository(db.anatomyDao);
    patientRepo = DriftPatientRepository(db.patientsDao);
    caseRepo = DriftCaseRepository(db.casesDao);
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds standard landmarks idempotently across all 8 models', () async {
    await anatomyRepo.ensureStandardLandmarksSeeded();
    final List<AnatomicalLandmark> firstLL = await anatomyRepo
        .getLandmarksForModel('lower_limb');
    await anatomyRepo.ensureStandardLandmarksSeeded();
    final List<AnatomicalLandmark> secondLL = await anatomyRepo
        .getLandmarksForModel('lower_limb');

    expect(firstLL.length, secondLL.length);
    expect(
      firstLL.map((l) => l.code),
      containsAll(<String>['MPT', 'FIB_HEAD', 'ISCH_TUB', 'MED_MAL']),
    );

    for (final AnatomyModelId model in AnatomyModelId.values) {
      final list = await anatomyRepo.getLandmarksForModel(model.value);
      expect(
        list,
        isNotEmpty,
        reason: 'Model ${model.value} should have seeded landmarks',
      );
    }
  });

  test(
    'manages custom landmarks in model-local coordinates with audit trail',
    () async {
      final Patient p = await patientRepo.createPatient(
        const PatientFormData(fullName: 'Synthetic Anatomy Patient'),
      );
      final Case c = await caseRepo.createCase(
        CaseFormData(
          patientId: p.id,
          domain: 'prosthetics',
          anatomicalRegion: 'lower_limb',
          laterality: 'right',
        ),
      );

      final AnatomicalLandmark created = await anatomyRepo.createCustomLandmark(
        clinicId: c.clinicId,
        patientId: p.id,
        modelId: 'lower_limb',
        code: 'scar_lat',
        label: 'Lateral scar margin',
        anatomicalRegion: 'lower_limb',
        laterality: 'right',
        position: const Vec3(0.21, -0.22, 0.05),
        notes: 'Monitor pressure',
      );
      expect(created.code, 'SCAR_LAT');
      expect(created.isCustom, isTrue);
      expect(created.posX, closeTo(0.21, 0.0001));

      await anatomyRepo.renameCustomLandmark(
        landmarkId: created.id,
        newLabel: 'Adherent lateral scar',
        newNotes: 'Updated note',
      );

      final listAfterRename = await anatomyRepo.getLandmarksForModel(
        'lower_limb',
      );
      final renamed = listAfterRename.firstWhere((l) => l.id == created.id);
      expect(renamed.label, 'Adherent lateral scar');
      expect(renamed.revision, 2);

      await anatomyRepo.deleteCustomLandmark(created.id);
      final listAfterDelete = await anatomyRepo.getLandmarksForModel(
        'lower_limb',
      );
      expect(listAfterDelete.where((l) => l.id == created.id), isEmpty);
    },
  );

  test(
    'persists 3D line and circumferential plane annotations per case',
    () async {
      final Patient p = await patientRepo.createPatient(
        const PatientFormData(fullName: 'Synthetic 3D Annotation Patient'),
      );
      final Case c = await caseRepo.createCase(
        CaseFormData(
          patientId: p.id,
          domain: 'prosthetics',
          anatomicalRegion: 'lower_limb',
          laterality: 'left',
        ),
      );

      final AnatomicalAnnotation line = await anatomyRepo.createAnnotation(
        caseId: c.id,
        modelId: 'lower_limb',
        annotationType: 'line',
        geometry: const AnatomyAnnotationGeometry(
          points: <Vec3>[Vec3(0.14, 0.0, 0.13), Vec3(0.14, -0.45, 0.04)],
          label: 'MPT → DIST_RES_LIMB',
        ),
        notes: 'Residual limb reference line',
      );
      final AnatomicalAnnotation plane = await anatomyRepo.createAnnotation(
        caseId: c.id,
        modelId: 'lower_limb',
        annotationType: 'plane',
        geometry: const AnatomyAnnotationGeometry(
          points: <Vec3>[Vec3(0, -0.2, 0)],
          planeY: -0.2,
          planeRadiusX: 0.22,
          planeRadiusZ: 0.19,
          label: 'Calf plane',
        ),
      );

      final saved =
          await anatomyRepo
              .watchCaseAnnotations(c.id, modelId: 'lower_limb')
              .first;
      expect(saved.map((a) => a.id), containsAll(<String>[line.id, plane.id]));

      await anatomyRepo.deleteAnnotation(line.id);
      final remaining =
          await anatomyRepo
              .watchCaseAnnotations(c.id, modelId: 'lower_limb')
              .first;
      expect(remaining.map((a) => a.id), <String>[plane.id]);
    },
  );
}
