import 'package:drift/drift.dart';

import 'core_tables.dart';

/// Casting stage records.
class CastingRecords extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get visitId => text().nullable().references(Visits, #id)();
  DateTimeColumn get castingDate =>
      dateTime().withDefault(currentDateAndTime)();
  TextColumn get method => text().nullable()();
  TextColumn get patientPosition => text().nullable()();
  TextColumn get materials => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get clinicianId => text().nullable().references(Profiles, #id)();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// 3D scan metadata records (STL/OBJ files stored outside SQL).
class ScanRecords extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get visitId => text().nullable().references(Visits, #id)();
  DateTimeColumn get scanDate => dateTime().withDefault(currentDateAndTime)();
  TextColumn get scannerInfo => text().nullable()();
  TextColumn get anatomicalRegion => text().nullable()();
  TextColumn get fileFormat => text()(); // stl | obj
  TextColumn get localPath => text().nullable()();
  TextColumn get storageKey => text().nullable()();
  IntColumn get fileSizeBytes => integer().nullable()();
  TextColumn get sha256Checksum => text().nullable()();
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

/// Device design & rectification records.
class DesignRecords extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  IntColumn get designVersion =>
      integer().withDefault(const Constant<int>(1))();
  TextColumn get deviceDesign => text().nullable()();
  TextColumn get material => text().nullable()();
  TextColumn get componentsJson =>
      text().withDefault(const Constant<String>('[]'))();
  TextColumn get suspension => text().nullable()();
  TextColumn get alignmentNotes => text().nullable()();
  TextColumn get rectificationNotes => text().nullable()();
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

/// Fabrication workflow records.
class FabricationRecords extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get technicianId => text().nullable().references(Profiles, #id)();
  DateTimeColumn get startedAt => dateTime().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  TextColumn get materialsUsed => text().nullable()();
  TextColumn get componentsUsedJson =>
      text().withDefault(const Constant<String>('[]'))();
  TextColumn get instructions => text().nullable()();
  TextColumn get qualityChecksJson =>
      text().withDefault(const Constant<String>('{}'))();
  TextColumn get remarks => text().nullable()();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Trial & fitting observations.
class FittingRecords extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get visitId => text().nullable().references(Visits, #id)();
  DateTimeColumn get trialDate => dateTime().withDefault(currentDateAndTime)();
  TextColumn get alignmentNotes => text().nullable()();
  TextColumn get pressureAreas => text().nullable()();
  IntColumn get comfortScore => integer().nullable()();
  TextColumn get gaitObservations => text().nullable()();
  TextColumn get romNotes => text().nullable()();
  TextColumn get patientFeedback => text().nullable()();
  TextColumn get modifications => text().nullable()();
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

/// Device delivery records.
class DeliveryRecords extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  DateTimeColumn get deliveryDate =>
      dateTime().withDefault(currentDateAndTime)();
  TextColumn get deviceSummary => text().nullable()();
  TextColumn get patientEducation => text().nullable()();
  TextColumn get wearingInstructions => text().nullable()();
  TextColumn get maintenanceInstructions => text().nullable()();
  TextColumn get deliveredBy => text().nullable().references(Profiles, #id)();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Follow-up scheduling & outcomes.
class FollowUps extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get patientId => text().references(Patients, #id)();
  DateTimeColumn get scheduledDate => dateTime()();
  DateTimeColumn get completedDate => dateTime().nullable()();
  TextColumn get observations => text().nullable()();
  TextColumn get status =>
      text().withDefault(const Constant<String>('scheduled'))();
  TextColumn get clinicianId => text().nullable().references(Profiles, #id)();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
