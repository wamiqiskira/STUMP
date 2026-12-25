import 'package:drift/drift.dart';

/// Profiles table — authenticated users/clinicians.
class Profiles extends Table {
  TextColumn get id => text()();
  TextColumn get email => text().unique()();
  TextColumn get fullName => text()();
  TextColumn get defaultRole =>
      text().withDefault(const Constant<String>('prosthetist'))();
  TextColumn get registrationCode => text().nullable()();
  TextColumn get preferredLanguage =>
      text().withDefault(const Constant<String>('en'))();
  BoolColumn get isActive =>
      boolean().withDefault(const Constant<bool>(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Clinics table — multi-tenant root.
class Clinics extends Table {
  TextColumn get id => text()();
  TextColumn get code => text().unique()();
  TextColumn get name => text()();
  TextColumn get address => text().nullable()();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get brandingJson =>
      text().withDefault(const Constant<String>('{}'))();
  TextColumn get settingsJson =>
      text().withDefault(const Constant<String>('{}'))();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Clinic membership & RBAC roles.
class ClinicMembers extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get profileId => text().references(Profiles, #id)();
  TextColumn get role => text()();
  BoolColumn get isActive =>
      boolean().withDefault(const Constant<bool>(true))();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => <Set<Column<Object>>>[
    <Column<Object>>{clinicId, profileId},
  ];
}

/// Patient master table.
class Patients extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get patientNumber => text()();
  TextColumn get fullName => text()();
  DateTimeColumn get dateOfBirth => dateTime().nullable()();
  TextColumn get sex => text().nullable()();
  TextColumn get mobileNumber => text().nullable()();
  TextColumn get altPhone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get emergencyContact => text().nullable()();
  RealColumn get heightCm => real().nullable()();
  RealColumn get weightKg => real().nullable()();
  TextColumn get dominantHand => text().nullable()();
  TextColumn get occupation => text().nullable()();
  TextColumn get medicalHistory => text().nullable()();
  TextColumn get surgicalHistory => text().nullable()();
  TextColumn get existingDevices => text().nullable()();
  TextColumn get allergies => text().nullable()();
  DateTimeColumn get registrationDate =>
      dateTime().withDefault(currentDateAndTime)();
  TextColumn get referringClinician => text().nullable()();
  TextColumn get referralHospital => text().nullable()();
  TextColumn get assignedClinicianId =>
      text().nullable().references(Profiles, #id)();
  DateTimeColumn get lastAccessedAt => dateTime().nullable()();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => <Set<Column<Object>>>[
    <Column<Object>>{clinicId, patientNumber},
  ];
}

/// Separate granular patient consents (data_processing, photography, ai_processing).
class PatientConsents extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get patientId => text().references(Patients, #id)();
  TextColumn get consentType => text()();
  BoolColumn get granted => boolean()();
  DateTimeColumn get grantedAt => dateTime().nullable()();
  DateTimeColumn get revokedAt => dateTime().nullable()();
  TextColumn get recordedBy => text().nullable().references(Profiles, #id)();
  TextColumn get notes => text().nullable()();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Hierarchical configurable P&O device categories.
class DeviceCategories extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().nullable().references(Clinics, #id)();
  TextColumn get parentId => text().nullable()();
  TextColumn get domain => text()(); // prosthetics | orthotics
  TextColumn get anatomicalRegion => text()();
  TextColumn get name => text()();
  TextColumn get code => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant<int>(0))();
  BoolColumn get isActive =>
      boolean().withDefault(const Constant<bool>(true))();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Configurable device catalog entries & design attribute schemas.
class Devices extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().nullable().references(Clinics, #id)();
  TextColumn get categoryId => text().references(DeviceCategories, #id)();
  TextColumn get name => text()();
  TextColumn get code => text()();
  TextColumn get description => text().nullable()();
  TextColumn get designAttributesSchemaJson =>
      text().withDefault(const Constant<String>('{}'))();
  BoolColumn get isActive =>
      boolean().withDefault(const Constant<bool>(true))();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Clinical cases / jobs linked to patients.
class Cases extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get patientId => text().references(Patients, #id)();
  TextColumn get jobNumber => text()();
  DateTimeColumn get registrationDate =>
      dateTime().withDefault(currentDateAndTime)();
  TextColumn get domain => text()();
  TextColumn get anatomicalRegion => text()();
  TextColumn get deviceId => text().nullable().references(Devices, #id)();
  TextColumn get deviceNameSnapshot => text().nullable()();
  TextColumn get designJson =>
      text().withDefault(const Constant<String>('{}'))();
  TextColumn get laterality => text()();
  TextColumn get diagnosis => text().nullable()();
  TextColumn get referralInfo => text().nullable()();
  TextColumn get clinicianId => text().nullable().references(Profiles, #id)();
  TextColumn get technicianId => text().nullable().references(Profiles, #id)();
  TextColumn get priority =>
      text().withDefault(const Constant<String>('routine'))();
  TextColumn get status =>
      text().withDefault(const Constant<String>('registered'))();
  TextColumn get notes => text().nullable()();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => <Set<Column<Object>>>[
    <Column<Object>>{clinicId, jobNumber},
  ];
}

/// Individual clinical visits per case.
class Visits extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get patientId => text().references(Patients, #id)();
  TextColumn get clinicianId => text().nullable().references(Profiles, #id)();
  DateTimeColumn get visitDate => dateTime().withDefault(currentDateAndTime)();
  TextColumn get visitType => text()();
  TextColumn get summary => text().nullable()();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
