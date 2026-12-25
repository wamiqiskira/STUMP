// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ai_dao.dart';

// ignore_for_file: type=lint
mixin _$AiDaoMixin on DatabaseAccessor<AppDatabase> {
  $ClinicsTable get clinics => attachedDatabase.clinics;
  $ProfilesTable get profiles => attachedDatabase.profiles;
  $PatientsTable get patients => attachedDatabase.patients;
  $DeviceCategoriesTable get deviceCategories =>
      attachedDatabase.deviceCategories;
  $DevicesTable get devices => attachedDatabase.devices;
  $CasesTable get cases => attachedDatabase.cases;
  $PatientConsentsTable get patientConsents => attachedDatabase.patientConsents;
  $VisitsTable get visits => attachedDatabase.visits;
  $ClinicalHistoriesTable get clinicalHistories =>
      attachedDatabase.clinicalHistories;
  $AiSessionsTable get aiSessions => attachedDatabase.aiSessions;
  $AiTranscriptsTable get aiTranscripts => attachedDatabase.aiTranscripts;
  $AiExtractionsTable get aiExtractions => attachedDatabase.aiExtractions;
  $AiWalletsTable get aiWallets => attachedDatabase.aiWallets;
  $AiTransactionsTable get aiTransactions => attachedDatabase.aiTransactions;
  $AiUsageTable get aiUsage => attachedDatabase.aiUsage;
  $AuditLogsTable get auditLogs => attachedDatabase.auditLogs;
  $SyncOperationsTable get syncOperations => attachedDatabase.syncOperations;
  AiDaoManager get managers => AiDaoManager(this);
}

class AiDaoManager {
  final _$AiDaoMixin _db;
  AiDaoManager(this._db);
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
  $$PatientConsentsTableTableManager get patientConsents =>
      $$PatientConsentsTableTableManager(
        _db.attachedDatabase,
        _db.patientConsents,
      );
  $$VisitsTableTableManager get visits =>
      $$VisitsTableTableManager(_db.attachedDatabase, _db.visits);
  $$ClinicalHistoriesTableTableManager get clinicalHistories =>
      $$ClinicalHistoriesTableTableManager(
        _db.attachedDatabase,
        _db.clinicalHistories,
      );
  $$AiSessionsTableTableManager get aiSessions =>
      $$AiSessionsTableTableManager(_db.attachedDatabase, _db.aiSessions);
  $$AiTranscriptsTableTableManager get aiTranscripts =>
      $$AiTranscriptsTableTableManager(_db.attachedDatabase, _db.aiTranscripts);
  $$AiExtractionsTableTableManager get aiExtractions =>
      $$AiExtractionsTableTableManager(_db.attachedDatabase, _db.aiExtractions);
  $$AiWalletsTableTableManager get aiWallets =>
      $$AiWalletsTableTableManager(_db.attachedDatabase, _db.aiWallets);
  $$AiTransactionsTableTableManager get aiTransactions =>
      $$AiTransactionsTableTableManager(
        _db.attachedDatabase,
        _db.aiTransactions,
      );
  $$AiUsageTableTableManager get aiUsage =>
      $$AiUsageTableTableManager(_db.attachedDatabase, _db.aiUsage);
  $$AuditLogsTableTableManager get auditLogs =>
      $$AuditLogsTableTableManager(_db.attachedDatabase, _db.auditLogs);
  $$SyncOperationsTableTableManager get syncOperations =>
      $$SyncOperationsTableTableManager(
        _db.attachedDatabase,
        _db.syncOperations,
      );
}
