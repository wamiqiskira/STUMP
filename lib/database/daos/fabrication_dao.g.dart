// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'fabrication_dao.dart';

// ignore_for_file: type=lint
mixin _$FabricationDaoMixin on DatabaseAccessor<AppDatabase> {
  $ClinicsTable get clinics => attachedDatabase.clinics;
  $ProfilesTable get profiles => attachedDatabase.profiles;
  $PatientsTable get patients => attachedDatabase.patients;
  $DeviceCategoriesTable get deviceCategories =>
      attachedDatabase.deviceCategories;
  $DevicesTable get devices => attachedDatabase.devices;
  $CasesTable get cases => attachedDatabase.cases;
  $VisitsTable get visits => attachedDatabase.visits;
  $CastingRecordsTable get castingRecords => attachedDatabase.castingRecords;
  $ScanRecordsTable get scanRecords => attachedDatabase.scanRecords;
  $DesignRecordsTable get designRecords => attachedDatabase.designRecords;
  $FabricationRecordsTable get fabricationRecords =>
      attachedDatabase.fabricationRecords;
  $FittingRecordsTable get fittingRecords => attachedDatabase.fittingRecords;
  $DeliveryRecordsTable get deliveryRecords => attachedDatabase.deliveryRecords;
  $FollowUpsTable get followUps => attachedDatabase.followUps;
  $AuditLogsTable get auditLogs => attachedDatabase.auditLogs;
  $SyncOperationsTable get syncOperations => attachedDatabase.syncOperations;
  FabricationDaoManager get managers => FabricationDaoManager(this);
}

class FabricationDaoManager {
  final _$FabricationDaoMixin _db;
  FabricationDaoManager(this._db);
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
  $$CastingRecordsTableTableManager get castingRecords =>
      $$CastingRecordsTableTableManager(
        _db.attachedDatabase,
        _db.castingRecords,
      );
  $$ScanRecordsTableTableManager get scanRecords =>
      $$ScanRecordsTableTableManager(_db.attachedDatabase, _db.scanRecords);
  $$DesignRecordsTableTableManager get designRecords =>
      $$DesignRecordsTableTableManager(_db.attachedDatabase, _db.designRecords);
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
