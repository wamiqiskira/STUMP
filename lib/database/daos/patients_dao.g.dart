// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'patients_dao.dart';

// ignore_for_file: type=lint
mixin _$PatientsDaoMixin on DatabaseAccessor<AppDatabase> {
  $ClinicsTable get clinics => attachedDatabase.clinics;
  $ProfilesTable get profiles => attachedDatabase.profiles;
  $PatientsTable get patients => attachedDatabase.patients;
  $PatientConsentsTable get patientConsents => attachedDatabase.patientConsents;
  $DeviceCategoriesTable get deviceCategories =>
      attachedDatabase.deviceCategories;
  $DevicesTable get devices => attachedDatabase.devices;
  $CasesTable get cases => attachedDatabase.cases;
  $VisitsTable get visits => attachedDatabase.visits;
  $MeasurementTemplatesTable get measurementTemplates =>
      attachedDatabase.measurementTemplates;
  $TemplateVersionsTable get templateVersions =>
      attachedDatabase.templateVersions;
  $MeasurementsTable get measurements => attachedDatabase.measurements;
  $ClinicalHistoriesTable get clinicalHistories =>
      attachedDatabase.clinicalHistories;
  $PhotographsTable get photographs => attachedDatabase.photographs;
  $DocumentsTable get documents => attachedDatabase.documents;
  $FabricationRecordsTable get fabricationRecords =>
      attachedDatabase.fabricationRecords;
  $FittingRecordsTable get fittingRecords => attachedDatabase.fittingRecords;
  $DeliveryRecordsTable get deliveryRecords => attachedDatabase.deliveryRecords;
  $FollowUpsTable get followUps => attachedDatabase.followUps;
  $AuditLogsTable get auditLogs => attachedDatabase.auditLogs;
  $SyncOperationsTable get syncOperations => attachedDatabase.syncOperations;
  PatientsDaoManager get managers => PatientsDaoManager(this);
}

class PatientsDaoManager {
  final _$PatientsDaoMixin _db;
  PatientsDaoManager(this._db);
  $$ClinicsTableTableManager get clinics =>
      $$ClinicsTableTableManager(_db.attachedDatabase, _db.clinics);
  $$ProfilesTableTableManager get profiles =>
      $$ProfilesTableTableManager(_db.attachedDatabase, _db.profiles);
  $$PatientsTableTableManager get patients =>
      $$PatientsTableTableManager(_db.attachedDatabase, _db.patients);
  $$PatientConsentsTableTableManager get patientConsents =>
      $$PatientConsentsTableTableManager(
        _db.attachedDatabase,
        _db.patientConsents,
      );
  $$DeviceCategoriesTableTableManager get deviceCategories =>
      $$DeviceCategoriesTableTableManager(
        _db.attachedDatabase,
        _db.deviceCategories,
      );
  $$DevicesTableTableManager get devices =>
      $$DevicesTableTableManager(_db.attachedDatabase, _db.devices);
  $$CasesTableTableManager get cases =>
      $$CasesTableTableManager(_db.attachedDatabase, _db.cases);
  $$VisitsTableTableManager get visits =>
      $$VisitsTableTableManager(_db.attachedDatabase, _db.visits);
  $$MeasurementTemplatesTableTableManager get measurementTemplates =>
      $$MeasurementTemplatesTableTableManager(
        _db.attachedDatabase,
        _db.measurementTemplates,
      );
  $$TemplateVersionsTableTableManager get templateVersions =>
      $$TemplateVersionsTableTableManager(
        _db.attachedDatabase,
        _db.templateVersions,
      );
  $$MeasurementsTableTableManager get measurements =>
      $$MeasurementsTableTableManager(_db.attachedDatabase, _db.measurements);
  $$ClinicalHistoriesTableTableManager get clinicalHistories =>
      $$ClinicalHistoriesTableTableManager(
        _db.attachedDatabase,
        _db.clinicalHistories,
      );
  $$PhotographsTableTableManager get photographs =>
      $$PhotographsTableTableManager(_db.attachedDatabase, _db.photographs);
  $$DocumentsTableTableManager get documents =>
      $$DocumentsTableTableManager(_db.attachedDatabase, _db.documents);
  $$FabricationRecordsTableTableManager get fabricationRecords =>
      $$FabricationRecordsTableTableManager(
        _db.attachedDatabase,
        _db.fabricationRecords,
      );
  $$FittingRecordsTableTableManager get fittingRecords =>
      $$FittingRecordsTableTableManager(
        _db.attachedDatabase,
        _db.fittingRecords,
      );
  $$DeliveryRecordsTableTableManager get deliveryRecords =>
      $$DeliveryRecordsTableTableManager(
        _db.attachedDatabase,
        _db.deliveryRecords,
      );
  $$FollowUpsTableTableManager get followUps =>
      $$FollowUpsTableTableManager(_db.attachedDatabase, _db.followUps);
  $$AuditLogsTableTableManager get auditLogs =>
      $$AuditLogsTableTableManager(_db.attachedDatabase, _db.auditLogs);
  $$SyncOperationsTableTableManager get syncOperations =>
      $$SyncOperationsTableTableManager(
        _db.attachedDatabase,
        _db.syncOperations,
      );
}
