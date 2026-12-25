import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/core/constants/app_constants.dart';
import 'package:po_clinical_studio/database/daos/dashboard_dao.dart';
import 'package:po_clinical_studio/database/database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'initializes all 39 normalized tables with foreign keys enabled',
    () async {
      final int tableCount = await db.dashboardDao.countTables();
      expect(tableCount, AppConstants.expectedSchemaTableCount);

      final row = await db.customSelect('PRAGMA foreign_keys;').getSingle();
      expect(row.read<int>('foreign_keys'), 1);
    },
  );

  test(
    'rejects patient row referencing non-existent clinic (FK constraint)',
    () async {
      await expectLater(
        db
            .into(db.patients)
            .insert(
              PatientsCompanion.insert(
                id: 'orphan-patient',
                clinicId: 'missing-clinic-id',
                patientNumber: 'PO-2026-999999',
                fullName: 'Orphan Synthetic',
              ),
            ),
        throwsA(
          isA<SqliteException>().having(
            (SqliteException e) => e.message,
            'message',
            contains('FOREIGN KEY constraint failed'),
          ),
        ),
      );
    },
  );

  test(
    'DashboardDao returns live metrics, recents, activity, and search',
    () async {
      await db
          .into(db.clinics)
          .insert(
            ClinicsCompanion.insert(
              id: 'clinic-1',
              code: 'CLINIC-01',
              name: 'Test Rehab Clinic',
            ),
          );
      await db
          .into(db.profiles)
          .insert(
            ProfilesCompanion.insert(
              id: 'prof-1',
              email: 'clinician@example.org',
              fullName: 'Dr. Synthetic Clinician',
            ),
          );
      await db
          .into(db.patients)
          .insert(
            PatientsCompanion.insert(
              id: 'pat-1',
              clinicId: 'clinic-1',
              patientNumber: 'PO-2026-000001',
              fullName: 'Synthetic Test Patient',
            ),
          );
      await db
          .into(db.cases)
          .insert(
            CasesCompanion.insert(
              id: 'case-1',
              clinicId: 'clinic-1',
              patientId: 'pat-1',
              jobNumber: 'PO-2026-000001-01',
              domain: 'prosthetics',
              anatomicalRegion: 'lower_limb',
              laterality: 'right',
              status: const Value<String>('measurements_pending'),
            ),
          );
      await db
          .into(db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: 'audit-1',
              entityType: 'patients',
              entityId: 'pat-1',
              action: 'create',
              summary: 'Registered PO-2026-000001',
            ),
          );

      final DashboardMetrics metrics =
          await db.dashboardDao.watchDashboardMetrics().first;
      expect(metrics.totalPatients, 1);
      expect(metrics.activeCases, 1);
      expect(metrics.pendingMeasurements, 1);
      expect(metrics.completedCases, 0);

      final List<Patient> recent =
          await db.dashboardDao.watchRecentPatients().first;
      expect(recent.single.patientNumber, 'PO-2026-000001');

      final List<AuditLog> activities =
          await db.dashboardDao.watchRecentActivities().first;
      expect(activities.single.summary, 'Registered PO-2026-000001');

      final List<OverviewSearchResult> searchHits = await db.dashboardDao
          .searchOverview('PO-2026-000001');
      expect(searchHits.length, 2);
    },
  );
}
