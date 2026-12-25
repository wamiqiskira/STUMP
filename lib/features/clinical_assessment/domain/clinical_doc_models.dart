/// Configurable field specification for structured clinical forms (Part 11).
class ClinicalFieldSpec {
  const ClinicalFieldSpec({required this.key, required this.label, this.hint});

  final String key;
  final String label;
  final String? hint;
}

/// Standard structured clinical documentation field definitions.
class ClinicalDocSchemas {
  ClinicalDocSchemas._();

  static const List<ClinicalFieldSpec> generalExamFields = <ClinicalFieldSpec>[
    ClinicalFieldSpec(key: 'inspection', label: 'Inspection'),
    ClinicalFieldSpec(key: 'palpation', label: 'Palpation'),
    ClinicalFieldSpec(key: 'skin_condition', label: 'Skin condition'),
    ClinicalFieldSpec(key: 'scarring', label: 'Scarring'),
    ClinicalFieldSpec(key: 'swelling', label: 'Swelling'),
    ClinicalFieldSpec(key: 'pain', label: 'Pain'),
    ClinicalFieldSpec(key: 'range_of_motion', label: 'Range of motion'),
    ClinicalFieldSpec(key: 'muscle_strength', label: 'Muscle strength'),
    ClinicalFieldSpec(key: 'sensation', label: 'Sensation'),
    ClinicalFieldSpec(key: 'joint_stability', label: 'Joint stability'),
    ClinicalFieldSpec(key: 'deformity', label: 'Deformity'),
    ClinicalFieldSpec(key: 'gait', label: 'Gait'),
    ClinicalFieldSpec(key: 'balance', label: 'Balance'),
    ClinicalFieldSpec(key: 'functional_ability', label: 'Functional ability'),
  ];

  static const List<ClinicalFieldSpec> orthoticExamFields = <ClinicalFieldSpec>[
    ClinicalFieldSpec(
      key: 'deformity_flexibility',
      label: 'Flexible or rigid deformity',
    ),
    ClinicalFieldSpec(key: 'correctability', label: 'Correctability'),
    ClinicalFieldSpec(
      key: 'weight_bearing',
      label: 'Weight-bearing observations',
    ),
    ClinicalFieldSpec(
      key: 'non_weight_bearing',
      label: 'Non-weight-bearing observations',
    ),
    ClinicalFieldSpec(key: 'joint_alignment', label: 'Joint alignment'),
    ClinicalFieldSpec(key: 'muscle_imbalance', label: 'Muscle imbalance'),
    ClinicalFieldSpec(key: 'contractures', label: 'Contractures'),
    ClinicalFieldSpec(key: 'spasticity', label: 'Spasticity'),
    ClinicalFieldSpec(
      key: 'functional_limitations',
      label: 'Functional limitations',
    ),
    ClinicalFieldSpec(key: 'orthotic_objectives', label: 'Orthotic objectives'),
  ];

  static const List<ClinicalFieldSpec> prostheticExamFields =
      <ClinicalFieldSpec>[
        ClinicalFieldSpec(
          key: 'residual_limb_length',
          label: 'Residual limb length',
        ),
        ClinicalFieldSpec(
          key: 'residual_limb_shape',
          label: 'Residual limb shape',
        ),
        ClinicalFieldSpec(key: 'skin_condition', label: 'Skin condition'),
        ClinicalFieldSpec(key: 'scarring', label: 'Scarring'),
        ClinicalFieldSpec(key: 'bony_prominences', label: 'Bony prominences'),
        ClinicalFieldSpec(key: 'muscle_condition', label: 'Muscle condition'),
        ClinicalFieldSpec(key: 'contractures', label: 'Contractures'),
        ClinicalFieldSpec(key: 'joint_rom', label: 'Joint ROM'),
        ClinicalFieldSpec(key: 'sensation', label: 'Sensation'),
        ClinicalFieldSpec(key: 'socket_tolerance', label: 'Socket tolerance'),
        ClinicalFieldSpec(
          key: 'suspension_observations',
          label: 'Suspension observations',
        ),
        ClinicalFieldSpec(
          key: 'existing_prosthetic_problems',
          label: 'Existing prosthetic problems',
        ),
      ];

  static const List<ClinicalFieldSpec>
  clinicalHistoryFields = <ClinicalFieldSpec>[
    ClinicalFieldSpec(key: 'chief_complaint', label: 'Chief complaint'),
    ClinicalFieldSpec(
      key: 'history_of_present_illness',
      label: 'History of present illness',
    ),
    ClinicalFieldSpec(
      key: 'past_medical_history',
      label: 'Past medical history',
    ),
    ClinicalFieldSpec(key: 'surgical_history', label: 'Surgical history'),
    ClinicalFieldSpec(key: 'medication_history', label: 'Medication history'),
    ClinicalFieldSpec(
      key: 'po_history',
      label: 'Prosthetic / orthotic history',
    ),
    ClinicalFieldSpec(key: 'functional_history', label: 'Functional history'),
    ClinicalFieldSpec(key: 'patient_goals', label: 'Patient goals'),
    ClinicalFieldSpec(
      key: 'clinician_notes',
      label: 'Additional clinician notes',
    ),
  ];

  static const List<String> visitTypes = <String>[
    'Initial assessment',
    'Measurement',
    'Casting / scanning',
    'Trial fitting',
    'Delivery',
    'Follow-up',
    'General',
  ];

  static const List<String> noteTypes = <String>[
    'general',
    'structured',
    'measurement_linked',
    'photo_linked',
  ];

  static List<ClinicalFieldSpec> fieldsForAssessment(String type) {
    return switch (type) {
      'orthotic' => orthoticExamFields,
      'prosthetic' => prostheticExamFields,
      _ => generalExamFields,
    };
  }
}

class VisitInput {
  const VisitInput({
    required this.caseId,
    required this.patientId,
    required this.visitType,
    this.visitDate,
    this.summary,
  });

  final String caseId;
  final String patientId;
  final String visitType;
  final DateTime? visitDate;
  final String? summary;
}

class HistoryInput {
  const HistoryInput({
    required this.caseId,
    required this.patientId,
    required this.fields,
    this.source = 'manual',
    this.approved = false,
    this.existingHistoryId,
    this.visitId,
  });

  final String caseId;
  final String patientId;
  final Map<String, String> fields;
  final String source;
  final bool approved;
  final String? existingHistoryId;
  final String? visitId;
}

class AssessmentInput {
  const AssessmentInput({
    required this.caseId,
    required this.assessmentType,
    required this.findings,
    this.status = 'draft',
    this.existingAssessmentId,
    this.visitId,
  });

  final String caseId;
  final String assessmentType; // general | orthotic | prosthetic
  final Map<String, String> findings;
  final String status; // draft | reviewed
  final String? existingAssessmentId;
  final String? visitId;
}

class ClinicalNoteInput {
  const ClinicalNoteInput({
    required this.caseId,
    required this.body,
    this.noteType = 'general',
    this.existingNoteId,
    this.linkedEntityType,
    this.linkedEntityId,
    this.visitId,
  });

  final String caseId;
  final String body;
  final String noteType;
  final String? existingNoteId;
  final String? linkedEntityType;
  final String? linkedEntityId;
  final String? visitId;
}
