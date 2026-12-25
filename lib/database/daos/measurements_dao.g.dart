// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'measurements_dao.dart';

// ignore_for_file: type=lint
mixin _$MeasurementsDaoMixin on DatabaseAccessor<AppDatabase> {
  $ClinicsTable get clinics => attachedDatabase.clinics;
  $ProfilesTable get profiles => attachedDatabase.profiles;
  $PatientsTable get patients => attachedDatabase.patients;
  $DeviceCategoriesTable get deviceCategories =>
      attachedDatabase.deviceCategories;
  $DevicesTable get devices => attachedDatabase.devices;
  $CasesTable get cases => attachedDatabase.cases;
  $MeasurementTemplatesTable get measurementTemplates =>
      attachedDatabase.measurementTemplates;
  $TemplateVersionsTable get templateVersions =>
      attachedDatabase.templateVersions;
  $TemplateMeasurementsTable get templateMeasurements =>
      attachedDatabase.templateMeasurements;
  $VisitsTable get visits => attachedDatabase.visits;
  $MeasurementsTable get measurements => attachedDatabase.measurements;
  $MeasurementRevisionsTable get measurementRevisions =>
      attachedDatabase.measurementRevisions;
  $AuditLogsTable get auditLogs => attachedDatabase.auditLogs;
  $SyncOperationsTable get syncOperations => attachedDatabase.syncOperations;
  MeasurementsDaoManager get managers => MeasurementsDaoManager(this);
}

class MeasurementsDaoManager {
  final _$MeasurementsDaoMixin _db;
  MeasurementsDaoManager(this._db);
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
  $$TemplateMeasurementsTableTableManager get templateMeasurements =>
      $$TemplateMeasurementsTableTableManager(
        _db.attachedDatabase,
        _db.templateMeasurements,
      );
  $$VisitsTableTableManager get visits =>
      $$VisitsTableTableManager(_db.attachedDatabase, _db.visits);
  $$MeasurementsTableTableManager get measurements =>
      $$MeasurementsTableTableManager(_db.attachedDatabase, _db.measurements);
  $$MeasurementRevisionsTableTableManager get measurementRevisions =>
      $$MeasurementRevisionsTableTableManager(
        _db.attachedDatabase,
        _db.measurementRevisions,
      );
  $$AuditLogsTableTableManager get auditLogs =>
      $$AuditLogsTableTableManager(_db.attachedDatabase, _db.auditLogs);
  $$SyncOperationsTableTableManager get syncOperations =>
      $$SyncOperationsTableTableManager(
        _db.attachedDatabase,
        _db.syncOperations,
      );
}
