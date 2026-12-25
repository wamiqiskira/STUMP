// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'anatomy_dao.dart';

// ignore_for_file: type=lint
mixin _$AnatomyDaoMixin on DatabaseAccessor<AppDatabase> {
  $ClinicsTable get clinics => attachedDatabase.clinics;
  $ProfilesTable get profiles => attachedDatabase.profiles;
  $PatientsTable get patients => attachedDatabase.patients;
  $DeviceCategoriesTable get deviceCategories =>
      attachedDatabase.deviceCategories;
  $DevicesTable get devices => attachedDatabase.devices;
  $CasesTable get cases => attachedDatabase.cases;
  $AnatomicalLandmarksTable get anatomicalLandmarks =>
      attachedDatabase.anatomicalLandmarks;
  $AnatomicalAnnotationsTable get anatomicalAnnotations =>
      attachedDatabase.anatomicalAnnotations;
  $AuditLogsTable get auditLogs => attachedDatabase.auditLogs;
  $SyncOperationsTable get syncOperations => attachedDatabase.syncOperations;
  AnatomyDaoManager get managers => AnatomyDaoManager(this);
}

class AnatomyDaoManager {
  final _$AnatomyDaoMixin _db;
  AnatomyDaoManager(this._db);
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
  $$AnatomicalLandmarksTableTableManager get anatomicalLandmarks =>
      $$AnatomicalLandmarksTableTableManager(
        _db.attachedDatabase,
        _db.anatomicalLandmarks,
      );
  $$AnatomicalAnnotationsTableTableManager get anatomicalAnnotations =>
      $$AnatomicalAnnotationsTableTableManager(
        _db.attachedDatabase,
        _db.anatomicalAnnotations,
      );
  $$AuditLogsTableTableManager get auditLogs =>
      $$AuditLogsTableTableManager(_db.attachedDatabase, _db.auditLogs);
  $$SyncOperationsTableTableManager get syncOperations =>
      $$SyncOperationsTableTableManager(
        _db.attachedDatabase,
        _db.syncOperations,
      );
}
