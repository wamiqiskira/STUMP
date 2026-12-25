import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/features/ai_assistant/data/ai_gateway_service.dart';
import 'package:po_clinical_studio/features/ai_assistant/data/ai_interview_protocols.dart';
import 'package:po_clinical_studio/features/ai_assistant/domain/ai_models.dart';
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
    patient = await DriftPatientRepository(db.patientsDao).createPatient(
      const PatientFormData(
        fullName: 'Synthetic AI Patient',
        aiProcessingConsent: false,
      ),
    );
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
    'AiExtractionDraft handles missing fields, contradictions, and malformed JSON safely',
    () {
      final AiExtractionDraft malformed = AiExtractionDraft.fromRawJson(
        'not valid json {{{',
      );
      expect(malformed.chiefComplaint, isEmpty);
      expect(malformed.pastMedicalHistory, isEmpty);
      expect(malformed.unansweredQuestions, isNotEmpty);

      final AiExtractionDraft valid = AiExtractionDraft.fromRawJson(
        jsonEncode(<String, Object?>{
          'chief_complaint': 'Discomfort over distal tibia',
          'unanswered_questions': <String>['Exact date of amputation'],
          'contradictions': <String>[
            'Patient reported no falls earlier, later mentioned one fall last week',
          ],
        }),
      );
      expect(valid.chiefComplaint, 'Discomfort over distal tibia');
      expect(valid.surgicalHistory, isEmpty); // never invents missing fields
      expect(valid.unansweredQuestions.length, 1);
      expect(valid.contradictions.length, 1);
      expect(valid.label, 'ai_generated');
      expect(valid.reviewStatus, 'pending_review');
    },
  );

  test(
    'device-specific interview protocols load expected configurable items',
    () {
      final bk = AiInterviewProtocols.forCase(
        domain: 'prosthetics',
        deviceSnapshot: 'Transtibial / BK prosthesis',
      );
      expect(bk.isDraftProtocol, isTrue);
      expect(bk.questions, contains('Socket comfort & fit'));

      final afo = AiInterviewProtocols.forCase(
        domain: 'orthotics',
        deviceSnapshot: 'Solid AFO',
      );
      expect(afo.questions, contains('Toe clearance challenges'));

      final crow = AiInterviewProtocols.forCase(
        domain: 'orthotics',
        deviceSnapshot: 'CROW boot',
      );
      expect(crow.questions, contains('Diabetes-related foot history'));
    },
  );

  test(
    'offline fallback never fabricates clinical data and approval gate controls ClinicalHistory promotion',
    () async {
      expect(await db.aiDao.getActiveAiConsent(patient.id), isNull);

      final AiSession session = await db.aiDao.startSessionAtomic(
        caseId: clinicalCase.id,
        patientId: patient.id,
        mode: AiInterviewMode.combined,
        language: AiLanguage.hi,
      );
      await db.aiDao.appendTranscriptAtomic(
        sessionId: session.id,
        speaker: 'patient',
        textContent: 'Pain started 3 weeks ago.',
        isPendingUpload: true,
      );

      final AiExtractionResult offlineRes =
          await const OfflinePendingAiService().extractHistory(
            clinicId: clinicalCase.clinicId,
            accessToken: '',
            sessionId: session.id,
            language: AiLanguage.hi,
            protocolTitle: 'Prosthetic',
            transcript: 'Pain started 3 weeks ago.',
          );
      expect(offlineRes.isPendingCloudProcessing, isTrue);
      expect(offlineRes.draft.chiefComplaint, isEmpty);

      // Save ai_generated draft: ClinicalHistories MUST remain empty until approved!
      final AiExtraction draft = await db.aiDao.saveDraftExtractionAtomic(
        sessionId: session.id,
        draft: const AiExtractionDraft(
          chiefComplaint: 'Pain for 3 weeks',
          unansweredQuestions: <String>['Pain scale 0-10'],
        ),
      );
      expect(draft.label, 'ai_generated');
      expect(draft.reviewStatus, 'pending_review');
      expect(await db.select(db.clinicalHistories).get(), isEmpty);

      // Clinician explicitly approves edited draft
      final ClinicalHistory promoted = await db.aiDao
          .approveExtractionToHistoryAtomic(
            extractionId: draft.id,
            reviewedDraft: const AiExtractionDraft(
              chiefComplaint:
                  'Patient reports pain for 3 weeks (clinician verified)',
            ),
          );
      expect(promoted.source, 'ai_clinician_approved');
      expect(promoted.approvedBy, isNotNull);
      expect(promoted.approvedAt, isNotNull);
    },
  );
}
