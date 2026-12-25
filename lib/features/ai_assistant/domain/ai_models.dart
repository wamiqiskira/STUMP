import 'dart:convert';

/// All 4 clinical interview modes required by Part 12.1.
enum AiInterviewMode {
  patient('patient', 'Patient interview'),
  caregiver('caregiver', 'Caregiver interview'),
  clinicianDictation('clinician_dictation', 'Clinician dictation'),
  combined('combined', 'Combined interview');

  const AiInterviewMode(this.value, this.label);
  final String value;
  final String label;

  static AiInterviewMode fromValue(String raw) {
    return AiInterviewMode.values.firstWhere(
      (m) => m.value == raw,
      orElse: () => AiInterviewMode.patient,
    );
  }
}

/// Supported languages (English, Hindi, and extensible architecture for Marathi).
enum AiLanguage {
  en('en', 'English'),
  hi('hi', 'Hindi (हिन्दी)'),
  mr('mr', 'Marathi (मराठी)');

  const AiLanguage(this.code, this.label);
  final String code;
  final String label;

  static AiLanguage fromCode(String raw) {
    return AiLanguage.values.firstWhere(
      (l) => l.code == raw,
      orElse: () => AiLanguage.en,
    );
  }
}

/// All 12 editable structured sections required by Part 12.6.
class AiExtractionDraft {
  const AiExtractionDraft({
    this.chiefComplaint = '',
    this.historyOfPresentIllness = '',
    this.pastMedicalHistory = '',
    this.surgicalHistory = '',
    this.medicationHistory = '',
    this.poHistory = '',
    this.functionalHistory = '',
    this.relevantExaminationHistory = '',
    this.patientGoals = '',
    this.additionalClinicianNotes = '',
    this.unansweredQuestions = const <String>[],
    this.contradictions = const <String>[],
    this.label = 'ai_generated',
    this.reviewStatus = 'pending_review',
  });

  final String chiefComplaint;
  final String historyOfPresentIllness;
  final String pastMedicalHistory;
  final String surgicalHistory;
  final String medicationHistory;
  final String poHistory;
  final String functionalHistory;
  final String relevantExaminationHistory;
  final String patientGoals;
  final String additionalClinicianNotes;
  final List<String> unansweredQuestions;
  final List<String> contradictions;
  final String label;
  final String reviewStatus;

  Map<String, String> toStructuredHistoryMap() => <String, String>{
    'chief_complaint': chiefComplaint.trim(),
    'history_of_present_illness': historyOfPresentIllness.trim(),
    'past_medical_history': pastMedicalHistory.trim(),
    'surgical_history': surgicalHistory.trim(),
    'medication_history': medicationHistory.trim(),
    'po_history': poHistory.trim(),
    'functional_history': functionalHistory.trim(),
    'relevant_examination_history': relevantExaminationHistory.trim(),
    'patient_goals': patientGoals.trim(),
    'additional_clinician_notes': additionalClinicianNotes.trim(),
  };

  String toPayloadJson() => jsonEncode(toStructuredHistoryMap());

  String get unansweredJson => jsonEncode(unansweredQuestions);
  String get contradictionsJson => jsonEncode(contradictions);

  /// Safely parses untrusted AI JSON output without inventing missing values.
  factory AiExtractionDraft.fromRawJson(String rawJson) {
    try {
      final Object? decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, Object?>) {
        return const AiExtractionDraft(
          unansweredQuestions: <String>[
            'Structured AI output could not be parsed; please review transcript manually.',
          ],
        );
      }
      List<String> strList(Object? v) {
        if (v is List<Object?>) {
          return v
              .map((Object? e) => e?.toString().trim() ?? '')
              .where((String s) => s.isNotEmpty)
              .toList();
        }
        return const <String>[];
      }

      String strVal(Object? v) => v == null ? '' : v.toString().trim();

      return AiExtractionDraft(
        chiefComplaint: strVal(decoded['chief_complaint']),
        historyOfPresentIllness: strVal(decoded['history_of_present_illness']),
        pastMedicalHistory: strVal(decoded['past_medical_history']),
        surgicalHistory: strVal(decoded['surgical_history']),
        medicationHistory: strVal(decoded['medication_history']),
        poHistory: strVal(decoded['po_history']),
        functionalHistory: strVal(decoded['functional_history']),
        relevantExaminationHistory: strVal(
          decoded['relevant_examination_history'],
        ),
        patientGoals: strVal(decoded['patient_goals']),
        additionalClinicianNotes: strVal(decoded['additional_clinician_notes']),
        unansweredQuestions: strList(decoded['unanswered_questions']),
        contradictions: strList(decoded['contradictions']),
      );
    } catch (_) {
      return const AiExtractionDraft(
        unansweredQuestions: <String>[
          'Malformed AI response received; no clinical fields were auto-filled.',
        ],
      );
    }
  }
}

/// Configurable credit plan defaults (illustrative, Part 13.2).
class AiPlanQuotaDefaults {
  AiPlanQuotaDefaults._();

  static const double studentMonthly = 100.0;
  static const double professionalMonthly = 500.0;
  static const double clinicMonthly = 2000.0;
}
