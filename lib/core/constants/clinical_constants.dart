/// Primary P&O clinical domain categories.
enum DeviceDomain {
  prosthetics('prosthetics', 'Prosthetics'),
  orthotics('orthotics', 'Orthotics');

  const DeviceDomain(this.value, this.label);
  final String value;
  final String label;
}

/// Anatomical laterality applicable to cases, measurements, and landmarks.
enum Laterality {
  right('right', 'Right'),
  left('left', 'Left'),
  bilateral('bilateral', 'Bilateral'),
  midline('midline', 'Midline'),
  notApplicable('not_applicable', 'Not applicable');

  const Laterality(this.value, this.label);
  final String value;
  final String label;
}

/// Configurable lifecycle statuses for clinical cases (Part 6.3).
enum CaseStatus {
  registered('registered', 'Registered'),
  assessment('assessment', 'Assessment'),
  measurementsPending('measurements_pending', 'Measurements pending'),
  measurementsCompleted('measurements_completed', 'Measurements completed'),
  castingScanning('casting_scanning', 'Casting / scanning'),
  design('design', 'Design'),
  fabrication('fabrication', 'Fabrication'),
  trialFitting('trial_fitting', 'Trial fitting'),
  modification('modification', 'Modification'),
  delivered('delivered', 'Delivered'),
  followUp('follow_up', 'Follow-up'),
  closed('closed', 'Closed');

  const CaseStatus(this.value, this.label);
  final String value;
  final String label;

  static const Set<String> completedValues = <String>{'delivered', 'closed'};
  static const Set<String> awaitingFittingValues = <String>{
    'trial_fitting',
    'modification',
  };

  static CaseStatus fromValue(String raw) {
    return CaseStatus.values.firstWhere(
      (s) => s.value == raw,
      orElse: () => CaseStatus.registered,
    );
  }
}

/// Application RBAC roles enforced server-side (Part 19).
enum UserRole {
  platformAdmin('platform_admin', 'Platform administrator'),
  clinicAdmin('clinic_admin', 'Clinic administrator'),
  prosthetist('prosthetist', 'Prosthetist'),
  orthotist('orthotist', 'Orthotist'),
  technician('technician', 'Technician'),
  student('student', 'Student'),
  supervisor('supervisor', 'Supervisor'),
  readOnly('read_only', 'Read-only user');

  const UserRole(this.value, this.label);
  final String value;
  final String label;
}

/// Synchronization status values stored in `sync_operations`.
enum SyncOperationState {
  pending('pending', 'Pending'),
  inProgress('in_progress', 'Syncing'),
  synced('synced', 'Synced'),
  failed('failed', 'Failed'),
  conflict('conflict', 'Conflict');

  const SyncOperationState(this.value, this.label);
  final String value;
  final String label;
}

/// Separate granular patient consent types aligned with privacy governance.
enum ConsentType {
  dataProcessing('data_processing', 'Data processing consent'),
  photography('photography', 'Clinical photography consent'),
  aiProcessing('ai_processing', 'AI voice/text processing consent');

  const ConsentType(this.value, this.label);
  final String value;
  final String label;

  static ConsentType fromValue(String raw) {
    return ConsentType.values.firstWhere(
      (c) => c.value == raw,
      orElse: () => ConsentType.dataProcessing,
    );
  }
}

/// Clinically relevant sex options for patient registration.
enum PatientSex {
  female('female', 'Female'),
  male('male', 'Male'),
  intersex('intersex', 'Intersex'),
  other('other', 'Other'),
  unspecified('unspecified', 'Prefer not to state');

  const PatientSex(this.value, this.label);
  final String value;
  final String label;

  static PatientSex? fromValue(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final PatientSex s in PatientSex.values) {
      if (s.value == raw) return s;
    }
    return null;
  }
}

/// Dominant hand options for patient registration.
enum DominantHand {
  right('right', 'Right'),
  left('left', 'Left'),
  ambidextrous('ambidextrous', 'Ambidextrous'),
  unspecified('unspecified', 'Not specified');

  const DominantHand(this.value, this.label);
  final String value;
  final String label;

  static DominantHand? fromValue(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final DominantHand h in DominantHand.values) {
      if (h.value == raw) return h;
    }
    return null;
  }
}

/// Primary anatomical regions for cases, devices, and templates (Part 6.2).
enum AnatomicalRegion {
  upperLimb('upper_limb', 'Upper limb'),
  lowerLimb('lower_limb', 'Lower limb'),
  spineTrunk('spine_trunk', 'Spine / trunk'),
  cranial('cranial', 'Cranial'),
  other('other', 'Other');

  const AnatomicalRegion(this.value, this.label);
  final String value;
  final String label;

  static AnatomicalRegion fromValue(String raw) {
    return AnatomicalRegion.values.firstWhere(
      (r) => r.value == raw,
      orElse: () => AnatomicalRegion.other,
    );
  }
}

/// Case priority levels for clinical triage and workshop scheduling.
enum CasePriority {
  routine('routine', 'Routine'),
  urgent('urgent', 'Urgent'),
  emergency('emergency', 'Emergency');

  const CasePriority(this.value, this.label);
  final String value;
  final String label;

  static CasePriority fromValue(String raw) {
    return CasePriority.values.firstWhere(
      (p) => p.value == raw,
      orElse: () => CasePriority.routine,
    );
  }
}

/// All 14 supported measurement types in the universal engine (Part 8.1).
enum MeasurementType {
  circumference('circumference', 'Circumference', true),
  linearLength('linear_length', 'Linear length', true),
  jointToJoint('joint_to_joint', 'Joint-to-joint length', true),
  landmarkToLandmark(
    'landmark_to_landmark',
    'Landmark-to-landmark distance',
    true,
  ),
  apDiameter('ap_diameter', 'AP diameter', true),
  mlDiameter('ml_diameter', 'ML diameter', true),
  width('width', 'Width', true),
  depth('depth', 'Depth', true),
  angle('angle', 'Angle', true),
  rangeOfMotion('range_of_motion', 'Range of motion', true),
  manualNumeric('manual_numeric', 'Manual numerical entry', true),
  qualitative('qualitative', 'Qualitative observation', false),
  photoAnnotation('photo_annotation', 'Photo-based measurement', true),
  landmark3d('landmark_3d', '3D landmark distance', true);

  const MeasurementType(this.value, this.label, this.isNumeric);
  final String value;
  final String label;
  final bool isNumeric;

  static MeasurementType fromValue(String raw) {
    return MeasurementType.values.firstWhere(
      (m) => m.value == raw,
      orElse: () => MeasurementType.manualNumeric,
    );
  }
}

/// All 8 clinical measurement methods (Part 8.4).
enum MeasurementMethod {
  measuringTape('measuring_tape', 'Measuring tape'),
  slidingCalliper('sliding_calliper', 'Sliding calliper'),
  spreadingCalliper('spreading_calliper', 'Spreading calliper'),
  goniometer('goniometer', 'Goniometer'),
  anthropometer('anthropometer', 'Anthropometer'),
  manualEntry('manual_entry', 'Manual clinical entry'),
  digitalImage('digital_image', 'Digital measurement from image'),
  anatomical3d('anatomical_3d', '3D anatomical measurement');

  const MeasurementMethod(this.value, this.label);
  final String value;
  final String label;

  static MeasurementMethod fromValue(String raw) {
    return MeasurementMethod.values.firstWhere(
      (m) => m.value == raw,
      orElse: () => MeasurementMethod.manualEntry,
    );
  }
}

/// Clinical governance review status for versioned templates (Part 9).
enum TemplateReviewStatus {
  draft('draft', 'DRAFT'),
  inReview('in_review', 'In review'),
  clinicallyReviewed('clinically_reviewed', 'Clinically reviewed'),
  archived('archived', 'Archived');

  const TemplateReviewStatus(this.value, this.label);
  final String value;
  final String label;

  static TemplateReviewStatus fromValue(String raw) {
    return TemplateReviewStatus.values.firstWhere(
      (s) => s.value == raw,
      orElse: () => TemplateReviewStatus.draft,
    );
  }
}
