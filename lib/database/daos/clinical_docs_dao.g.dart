// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'clinical_docs_dao.dart';

// ignore_for_file: type=lint
mixin _$ClinicalDocsDaoMixin on DatabaseAccessor<AppDatabase> {
  $ClinicsTable get clinics => attachedDatabase.clinics;
  $ProfilesTable get profiles => attachedDatabase.profiles;
  $PatientsTable get patients => attachedDatabase.patients;
  $DeviceCategoriesTable get deviceCategories =>
      attachedDatabase.deviceCategories;
  $DevicesTable get devices => attachedDatabase.devices;
  $CasesTable get cases => attachedDatabase.cases;
  $VisitsTable get visits => attachedDatabase.visits;
  $ClinicalHistoriesTable get clinicalHistories =>
      attachedDatabase.clinicalHistories;
  $ClinicalAssessmentsTable get clinicalAssessments =>
      attachedDatabase.clinicalAssessments;
  $ClinicalNotesTable get clinicalNotes => attachedDatabase.clinicalNotes;
  $AuditLogsTable get auditLogs => attachedDatabase.auditLogs;
  $SyncOperationsTable get syncOperations => attachedDatabase.syncOperations;
  ClinicalDocsDaoManager get managers => ClinicalDocsDaoManager(this);
}

class ClinicalDocsDaoManager {
  final _$ClinicalDocsDaoMixin _db;
  ClinicalDocsDaoManager(this._db);
  $$ClinicsTableTableManager get clinics =>
      $$ClinicsTableTableManager(_db.attachedDatabase, _db.clinics);
  $$ProfilesTableTableManager get profiles =>
      $$ProfilesTableTableManager(_db.attachedDatabase, _db.profiles);
  $$PatientsTableTableManager get patients =>
      $$PatientsTableTableManager(_db.attachedDatabase, _db.patients);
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
  $$ClinicalHistoriesTableTableManager get clinicalHistories =>
      $$ClinicalHistoriesTableTableManager(
        _db.attachedDatabase,
        _db.clinicalHistories,
      );
  $$ClinicalAssessmentsTableTableManager get clinicalAssessments =>
      $$ClinicalAssessmentsTableTableManager(
        _db.attachedDatabase,
        _db.clinicalAssessments,
      );
  $$ClinicalNotesTableTableManager get clinicalNotes =>
      $$ClinicalNotesTableTableManager(_db.attachedDatabase, _db.clinicalNotes);
  $$AuditLogsTableTableManager get auditLogs =>
      $$AuditLogsTableTableManager(_db.attachedDatabase, _db.auditLogs);
  $$SyncOperationsTableTableManager get syncOperations =>
      $$SyncOperationsTableTableManager(
        _db.attachedDatabase,
        _db.syncOperations,
      );
}
