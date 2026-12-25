import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/features/cases/domain/case_form_data.dart';
import 'package:po_clinical_studio/features/clinical_assessment/data/clinical_docs_repository.dart';
import 'package:po_clinical_studio/features/clinical_assessment/domain/clinical_doc_models.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';

void main() {
  late AppDatabase db;
  late ClinicalDocsRepository repo;
  late Patient patient;
  late Case clinicalCase;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
    patient = await db.patientsDao.createPatientAtomic(
      const PatientFormData(fullName: 'Neha Synthetic'),
    );
    clinicalCase = await db.casesDao.createCaseAtomic(
      CaseFormData(
        patientId: patient.id,
        domain: 'prosthetics',
        anatomicalRegion: 'lower_limb',
        deviceId: 'dev-pros-ll-bk',
        laterality: 'right',
      ),
    );
    repo = DriftClinicalDocsRepository(db.clinicalDocsDao);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'logs visits and saves general/orthotic/prosthetic assessments',
    () async {
      final visit = await repo.createVisit(
        VisitInput(
          caseId: clinicalCase.id,
          patientId: patient.id,
          visitType: 'Initial assessment',
          summary: 'Patient evaluated comfortably.',
        ),
      );
      expect(visit.visitType, 'Initial assessment');

      for (final String type in <String>['general', 'orthotic', 'prosthetic']) {
        final a = await repo.saveAssessment(
          AssessmentInput(
            caseId: clinicalCase.id,
            assessmentType: type,
            status: 'reviewed',
            findings: <String, String>{'skin_condition': 'Intact ($type)'},
          ),
        );
        expect(a.assessmentType, type);
        expect(a.findingsJson, contains('Intact ($type)'));
      }

      expect((await repo.watchCaseVisits(clinicalCase.id).first).length, 1);
      expect(
        (await repo.watchCaseAssessments(clinicalCase.id).first).length,
        3,
      );
    },
  );

  test('saves structured history and edits with revision bump', () async {
    final h1 = await repo.saveHistory(
      HistoryInput(
        caseId: clinicalCase.id,
        patientId: patient.id,
        fields: const <String, String>{'chief_complaint': 'Socket discomfort'},
      ),
    );
    final h2 = await repo.saveHistory(
      HistoryInput(
        caseId: clinicalCase.id,
        patientId: patient.id,
        existingHistoryId: h1.id,
        approved: true,
        fields: const <String, String>{
          'chief_complaint': 'Distal anterior socket discomfort',
          'patient_goals': 'Return to walking outdoors',
        },
      ),
    );
    expect(h2.revision, 2);
    expect(h2.approvedAt, isNotNull);
  });

  test('preserves note revision history across edits', () async {
    final n1 = await repo.saveNote(
      ClinicalNoteInput(caseId: clinicalCase.id, body: 'Initial fitting note.'),
    );
    final n2 = await repo.saveNote(
      ClinicalNoteInput(
        caseId: clinicalCase.id,
        existingNoteId: n1.id,
        body: 'Updated note: minor trimline relief planned.',
      ),
    );
    expect(n2.revision, 2);

    final revs = await repo.watchNoteRevisions(n1.id).first;
    expect(revs.length, 2);
    expect(revs.first.diffJson, contains('previous_body'));
    expect(revs.first.diffJson, contains('Initial fitting note.'));
  });
}
