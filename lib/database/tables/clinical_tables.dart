import 'package:drift/drift.dart';

import 'core_tables.dart';

/// Structured clinical histories (manual or clinician-approved AI draft).
class ClinicalHistories extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get patientId => text().references(Patients, #id)();
  TextColumn get caseId => text().nullable().references(Cases, #id)();
  TextColumn get visitId => text().nullable().references(Visits, #id)();
  TextColumn get source =>
      text().withDefault(const Constant<String>('manual'))();
  TextColumn get structuredJson =>
      text().withDefault(const Constant<String>('{}'))();
  TextColumn get recordedBy => text().nullable().references(Profiles, #id)();
  TextColumn get approvedBy => text().nullable().references(Profiles, #id)();
  DateTimeColumn get approvedAt => dateTime().nullable()();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Clinical notes (general, structured, measurement/photo-linked).
class ClinicalNotes extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get visitId => text().nullable().references(Visits, #id)();
  TextColumn get authorId => text().nullable().references(Profiles, #id)();
  TextColumn get noteType =>
      text().withDefault(const Constant<String>('general'))();
  TextColumn get body => text()();
  TextColumn get linkedEntityType => text().nullable()();
  TextColumn get linkedEntityId => text().nullable()();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// General, orthotic, and prosthetic clinical assessments.
class ClinicalAssessments extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get visitId => text().nullable().references(Visits, #id)();
  TextColumn get clinicianId => text().nullable().references(Profiles, #id)();
  TextColumn get assessmentType => text()(); // general | orthotic | prosthetic
  TextColumn get findingsJson =>
      text().withDefault(const Constant<String>('{}'))();
  TextColumn get status =>
      text().withDefault(const Constant<String>('draft'))();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Versioned measurement template metadata.
class MeasurementTemplates extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().nullable().references(Clinics, #id)();
  TextColumn get categoryId =>
      text().nullable().references(DeviceCategories, #id)();
  TextColumn get deviceId => text().nullable().references(Devices, #id)();
  TextColumn get name => text()();
  TextColumn get domain => text()();
  TextColumn get anatomicalRegion => text()();
  TextColumn get applicableLaterality =>
      text().withDefault(const Constant<String>('bilateral'))();
  TextColumn get reviewStatus =>
      text().withDefault(const Constant<String>('draft'))();
  TextColumn get authorName => text().nullable()();
  TextColumn get sourceRef => text().nullable()();
  TextColumn get license =>
      text().withDefault(const Constant<String>('CC-BY-4.0'))();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Immutable template version snapshots.
class TemplateVersions extends Table {
  TextColumn get id => text()();
  TextColumn get templateId => text().references(MeasurementTemplates, #id)();
  IntColumn get versionNumber => integer()();
  TextColumn get versionLabel => text()();
  TextColumn get changelog => text().nullable()();
  TextColumn get reviewedBy => text().nullable().references(Profiles, #id)();
  DateTimeColumn get reviewedAt => dateTime().nullable()();
  BoolColumn get isPublished =>
      boolean().withDefault(const Constant<bool>(false))();
  TextColumn get metadataJson =>
      text().withDefault(const Constant<String>('{}'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => <Set<Column<Object>>>[
    <Column<Object>>{templateId, versionNumber},
  ];
}

/// Ordered measurement field specifications inside a template version.
class TemplateMeasurements extends Table {
  TextColumn get id => text()();
  TextColumn get templateVersionId =>
      text().references(TemplateVersions, #id)();
  IntColumn get sortOrder => integer()();
  TextColumn get code => text()();
  TextColumn get label => text()();
  TextColumn get measurementType => text()();
  TextColumn get measurementMethod => text()();
  TextColumn get canonicalUnit => text()();
  TextColumn get allowedUnitsJson =>
      text().withDefault(const Constant<String>('[]'))();
  BoolColumn get isRequired =>
      boolean().withDefault(const Constant<bool>(false))();
  TextColumn get patientPosition => text().nullable()();
  TextColumn get landmarkCode => text().nullable()();
  TextColumn get instructions => text().nullable()();
  TextColumn get illustrationAsset => text().nullable()();
  TextColumn get validationRulesJson =>
      text().withDefault(const Constant<String>('{}'))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Recorded clinical measurements (canonical numeric value + display unit).
class Measurements extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get patientId => text().references(Patients, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get visitId => text().nullable().references(Visits, #id)();
  TextColumn get templateId =>
      text().nullable().references(MeasurementTemplates, #id)();
  TextColumn get templateVersionId =>
      text().nullable().references(TemplateVersions, #id)();
  TextColumn get measurementName => text()();
  TextColumn get measurementType => text()();
  RealColumn get numericValue => real().nullable()();
  TextColumn get textValue => text().nullable()();
  TextColumn get canonicalUnit => text()();
  TextColumn get displayUnit => text()();
  TextColumn get laterality => text()();
  TextColumn get anatomicalRegion => text().nullable()();
  TextColumn get anatomicalLandmark => text().nullable()();
  TextColumn get patientPosition => text().nullable()();
  TextColumn get measurementTechnique => text().nullable()();
  TextColumn get clinicianId => text().nullable().references(Profiles, #id)();
  DateTimeColumn get measuredAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get notes => text().nullable()();
  TextColumn get photographId => text().nullable()();
  TextColumn get annotation3dId => text().nullable()();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Append-only history of every measurement modification.
class MeasurementRevisions extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get measurementId => text().references(Measurements, #id)();
  RealColumn get previousNumericValue => real().nullable()();
  RealColumn get newNumericValue => real().nullable()();
  TextColumn get previousTextValue => text().nullable()();
  TextColumn get newTextValue => text().nullable()();
  TextColumn get unit => text()();
  TextColumn get reason => text().nullable()();
  TextColumn get changedBy => text().nullable().references(Profiles, #id)();
  DateTimeColumn get changedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Standard and custom 3D model-local anatomical landmarks.
class AnatomicalLandmarks extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().nullable().references(Clinics, #id)();
  TextColumn get patientId => text().nullable().references(Patients, #id)();
  TextColumn get modelId => text()();
  TextColumn get code => text()();
  TextColumn get label => text()();
  TextColumn get anatomicalRegion => text()();
  TextColumn get laterality =>
      text().withDefault(const Constant<String>('midline'))();
  RealColumn get posX => real()();
  RealColumn get posY => real()();
  RealColumn get posZ => real()();
  BoolColumn get isCustom =>
      boolean().withDefault(const Constant<bool>(false))();
  TextColumn get notes => text().nullable()();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Case-linked 3D anatomical annotations (points, lines, paths, planes).
class AnatomicalAnnotations extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get landmarkId =>
      text().nullable().references(AnatomicalLandmarks, #id)();
  TextColumn get modelId => text()();
  TextColumn get annotationType => text()();
  TextColumn get geometryJson => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get authorId => text().nullable().references(Profiles, #id)();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Clinical photograph metadata (binaries stored on disk / object storage).
class Photographs extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get patientId => text().references(Patients, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get visitId => text().nullable().references(Visits, #id)();
  TextColumn get category => text()();
  TextColumn get anatomicalRegion => text().nullable()();
  TextColumn get laterality => text().nullable()();
  TextColumn get localPath => text().nullable()();
  TextColumn get thumbnailPath => text().nullable()();
  TextColumn get storageKey => text().nullable()();
  TextColumn get sha256Checksum => text().nullable()();
  TextColumn get mimeType =>
      text().withDefault(const Constant<String>('image/jpeg'))();
  IntColumn get widthPx => integer().nullable()();
  IntColumn get heightPx => integer().nullable()();
  TextColumn get photographerId =>
      text().nullable().references(Profiles, #id)();
  TextColumn get consentId =>
      text().nullable().references(PatientConsents, #id)();
  DateTimeColumn get capturedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get uploadState =>
      text().withDefault(const Constant<String>('local_only'))();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Editable vector annotations kept separate from the original photograph.
class PhotoAnnotations extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get photographId => text().references(Photographs, #id)();
  TextColumn get authorId => text().nullable().references(Profiles, #id)();
  TextColumn get layersJson =>
      text().withDefault(const Constant<String>('[]'))();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Generated PDFs and external clinical documents.
class Documents extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get patientId => text().references(Patients, #id)();
  TextColumn get caseId => text().nullable().references(Cases, #id)();
  TextColumn get documentType => text()();
  TextColumn get title => text()();
  TextColumn get localPath => text().nullable()();
  TextColumn get storageKey => text().nullable()();
  TextColumn get sha256Checksum => text().nullable()();
  TextColumn get mimeType =>
      text().withDefault(const Constant<String>('application/pdf'))();
  TextColumn get generatedBy => text().nullable().references(Profiles, #id)();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Clinical prescriptions and device specifications.
class Prescriptions extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get prescriberId => text().nullable().references(Profiles, #id)();
  TextColumn get prescriptionJson =>
      text().withDefault(const Constant<String>('{}'))();
  TextColumn get status =>
      text().withDefault(const Constant<String>('draft'))();
  DateTimeColumn get signedAt => dateTime().nullable()();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
