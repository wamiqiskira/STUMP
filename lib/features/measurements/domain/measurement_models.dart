import '../../../database/database.dart';

/// Loaded template bundled with its latest immutable version and ordered fields.
class TemplateWithFields {
  const TemplateWithFields({
    required this.template,
    required this.version,
    required this.fields,
  });

  final MeasurementTemplate template;
  final TemplateVersion version;
  final List<TemplateMeasurement> fields;
}

/// Editable field specification used by the Template Builder.
class TemplateFieldDraft {
  const TemplateFieldDraft({
    required this.code,
    required this.label,
    required this.measurementType,
    required this.measurementMethod,
    required this.canonicalUnit,
    this.isRequired = false,
    this.patientPosition,
    this.landmarkCode,
    this.instructions,
    this.minHint,
    this.maxHint,
  });

  final String code;
  final String label;
  final String measurementType;
  final String measurementMethod;
  final String canonicalUnit;
  final bool isRequired;
  final String? patientPosition;
  final String? landmarkCode;
  final String? instructions;
  final double? minHint;
  final double? maxHint;
}

/// Input payload for saving a single clinical measurement (create or revision).
class MeasurementEntryInput {
  const MeasurementEntryInput({
    required this.caseId,
    required this.patientId,
    this.templateId,
    this.templateVersionId,
    required this.measurementName,
    required this.measurementType,
    this.numericValueDisplay,
    this.textValue,
    required this.canonicalUnit,
    required this.displayUnit,
    required this.laterality,
    this.anatomicalRegion,
    this.anatomicalLandmark,
    this.patientPosition,
    this.measurementTechnique,
    this.notes,
    this.correctionReason,
    this.existingMeasurementId,
  });

  final String caseId;
  final String patientId;
  final String? templateId;
  final String? templateVersionId;
  final String measurementName;
  final String measurementType;
  final double? numericValueDisplay;
  final String? textValue;
  final String canonicalUnit;
  final String displayUnit;
  final String laterality;
  final String? anatomicalRegion;
  final String? anatomicalLandmark;
  final String? patientPosition;
  final String? measurementTechnique;
  final String? notes;
  final String? correctionReason;
  final String? existingMeasurementId;
}

/// Paired Right vs Left measurement row for bilateral comparison view.
class BilateralComparisonRow {
  const BilateralComparisonRow({
    required this.measurementName,
    this.right,
    this.left,
  });

  final String measurementName;
  final Measurement? right;
  final Measurement? left;
}
