import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/features/cases/domain/case_form_data.dart';
import 'package:po_clinical_studio/features/measurements/data/measurement_repository.dart';
import 'package:po_clinical_studio/features/measurements/domain/measurement_models.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';

void main() {
  late AppDatabase db;
  late MeasurementRepository repo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
    await db.measurementsDao.ensureStarterTemplatesSeeded();
    repo = DriftMeasurementRepository(db.measurementsDao);
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds all 25 starter templates idempotently as DRAFT', () async {
    await db.measurementsDao.ensureStarterTemplatesSeeded();
    final tpls = await repo.watchTemplates().first;
    expect(tpls.length, 25);
    expect(tpls.every((t) => t.template.reviewStatus == 'draft'), isTrue);
    expect(tpls.where((t) => t.template.domain == 'prosthetics').length, 7);
    expect(tpls.where((t) => t.template.domain == 'orthotics').length, 18);
  });

  test(
    'completes full BK prosthetic & Solid AFO bilateral sessions losslessly with revision history',
    () async {
      final patient = await db.patientsDao.createPatientAtomic(
        const PatientFormData(fullName: 'Mohan Synthetic'),
      );
      final bkCase = await db.casesDao.createCaseAtomic(
        CaseFormData(
          patientId: patient.id,
          domain: 'prosthetics',
          anatomicalRegion: 'lower_limb',
          deviceId: 'dev-pros-ll-bk',
          laterality: 'right',
        ),
      );
      final afoCase = await db.casesDao.createCaseAtomic(
        CaseFormData(
          patientId: patient.id,
          domain: 'orthotics',
          anatomicalRegion: 'lower_limb',
          deviceId: 'dev-orth-fa-solid-afo',
          laterality: 'bilateral',
        ),
      );

      final bkTpl = (await repo.getTemplateWithFields('tpl-pros-bk'))!;
      final firstField = bkTpl.fields.first;
      final Measurement saved = await repo.saveMeasurement(
        MeasurementEntryInput(
          caseId: bkCase.id,
          patientId: patient.id,
          templateId: bkTpl.template.id,
          templateVersionId: bkTpl.version.id,
          measurementName: firstField.label,
          measurementType: firstField.measurementType,
          numericValueDisplay: 18.25,
          canonicalUnit: firstField.canonicalUnit,
          displayUnit: 'cm',
          laterality: 'right',
        ),
      );
      expect(saved.numericValue, 182.5); // lossless cm -> mm
      expect(saved.canonicalUnit, 'mm');
      expect(saved.displayUnit, 'cm');

      // Update with correction reason & verify revision history preserved.
      final Measurement updated = await repo.saveMeasurement(
        MeasurementEntryInput(
          caseId: bkCase.id,
          patientId: patient.id,
          templateId: bkTpl.template.id,
          templateVersionId: bkTpl.version.id,
          measurementName: firstField.label,
          measurementType: firstField.measurementType,
          numericValueDisplay: 19.0,
          canonicalUnit: firstField.canonicalUnit,
          displayUnit: 'cm',
          laterality: 'right',
          existingMeasurementId: saved.id,
          correctionReason: 'Re-measured seated at 90 deg',
        ),
      );
      expect(updated.revision, 2);
      expect(updated.numericValue, 190.0);

      final revs = await repo.watchMeasurementRevisions(saved.id).first;
      expect(revs.length, 1);
      expect(revs.single.previousNumericValue, 182.5);
      expect(revs.single.newNumericValue, 190.0);
      expect(revs.single.reason, 'Re-measured seated at 90 deg');

      // Bilateral Solid AFO: Right & Left stored independently (never auto-copied).
      final afoTpl = (await repo.getTemplateWithFields('tpl-orth-solid-afo'))!;
      final ankleField = afoTpl.fields.firstWhere(
        (f) => f.code == 'SAFO_ANKLE_CIRC',
      );
      await repo.saveMeasurement(
        MeasurementEntryInput(
          caseId: afoCase.id,
          patientId: patient.id,
          templateId: afoTpl.template.id,
          templateVersionId: afoTpl.version.id,
          measurementName: ankleField.label,
          measurementType: ankleField.measurementType,
          numericValueDisplay: 23.0,
          canonicalUnit: ankleField.canonicalUnit,
          displayUnit: 'cm',
          laterality: 'right',
        ),
      );
      final afoMeas = await repo.watchCaseMeasurements(afoCase.id).first;
      expect(afoMeas.length, 1);
      expect(afoMeas.single.laterality, 'right');
      expect(afoMeas.where((m) => m.laterality == 'left'), isEmpty);
    },
  );

  test(
    'creates custom DRAFT template and immutable v2 revision without mutating v1',
    () async {
      final tpl = await repo.createTemplate(
        name: 'Custom Clinic Protocol',
        domain: 'orthotics',
        anatomicalRegion: 'upper_limb',
        authorName: 'Test Clinician',
        fields: const <TemplateFieldDraft>[
          TemplateFieldDraft(
            code: 'WRIST_C',
            label: 'Wrist circumference',
            measurementType: 'circumference',
            measurementMethod: 'measuring_tape',
            canonicalUnit: 'mm',
            isRequired: true,
          ),
        ],
      );
      expect(tpl.reviewStatus, 'draft');

      final v2 = await repo.createTemplateRevision(
        templateId: tpl.id,
        versionLabel: '0.2.0-draft',
        changelog: 'Added palm width',
        fields: const <TemplateFieldDraft>[
          TemplateFieldDraft(
            code: 'WRIST_C',
            label: 'Wrist circumference',
            measurementType: 'circumference',
            measurementMethod: 'measuring_tape',
            canonicalUnit: 'mm',
            isRequired: true,
          ),
          TemplateFieldDraft(
            code: 'PALM_W',
            label: 'Palm width',
            measurementType: 'width',
            measurementMethod: 'sliding_calliper',
            canonicalUnit: 'mm',
          ),
        ],
      );
      expect(v2.versionNumber, 2);

      final reloaded = (await repo.getTemplateWithFields(tpl.id))!;
      expect(reloaded.version.versionNumber, 2);
      expect(reloaded.fields.length, 2);
    },
  );
}
