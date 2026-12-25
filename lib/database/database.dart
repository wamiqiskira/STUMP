import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../core/constants/app_constants.dart';
import 'daos/ai_dao.dart';
import 'daos/anatomy_dao.dart';
import 'daos/cases_dao.dart';
import 'daos/clinical_docs_dao.dart';
import 'daos/dashboard_dao.dart';
import 'daos/documents_dao.dart';
import 'daos/fabrication_dao.dart';
import 'daos/measurements_dao.dart';
import 'daos/media_dao.dart';
import 'daos/patients_dao.dart';
import 'tables/clinical_tables.dart';
import 'tables/core_tables.dart';
import 'tables/platform_tables.dart';
import 'tables/workflow_tables.dart';

part 'database.g.dart';

/// Primary offline-first Drift SQLite database containing all 39 normalized tables.
@DriftDatabase(
  tables: <Type>[
    // Core (9)
    Profiles,
    Clinics,
    ClinicMembers,
    Patients,
    PatientConsents,
    DeviceCategories,
    Devices,
    Cases,
    Visits,
    // Clinical & Media (14)
    ClinicalHistories,
    ClinicalNotes,
    ClinicalAssessments,
    MeasurementTemplates,
    TemplateVersions,
    TemplateMeasurements,
    Measurements,
    MeasurementRevisions,
    AnatomicalLandmarks,
    AnatomicalAnnotations,
    Photographs,
    PhotoAnnotations,
    Documents,
    Prescriptions,
    // Fabrication & Lifecycle Workflow (7)
    CastingRecords,
    ScanRecords,
    DesignRecords,
    FabricationRecords,
    FittingRecords,
    DeliveryRecords,
    FollowUps,
    // AI, Governance, Audit & Sync (9)
    AiSessions,
    AiTranscripts,
    AiExtractions,
    AiWallets,
    AiTransactions,
    AiUsage,
    AuditLogs,
    SyncOperations,
    SyncMetadata,
  ],
  daos: <Type>[
    DashboardDao,
    PatientsDao,
    CasesDao,
    MeasurementsDao,
    ClinicalDocsDao,
    MediaDao,
    AnatomyDao,
    AiDao,
    FabricationDao,
    DocumentsDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? _openDefaultConnection());

  /// Named constructor for unit and widget tests using an in-memory executor.
  AppDatabase.forTesting(super.executor);

  static QueryExecutor _openDefaultConnection() {
    return driftDatabase(name: AppConstants.databaseFileName);
  }

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON;');
    },
  );
}
