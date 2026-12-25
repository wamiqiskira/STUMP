import 'dart:async' show unawaited;

import 'package:drift/drift.dart';

import '../../core/constants/clinical_constants.dart';
import '../database.dart';
import '../tables/core_tables.dart';
import '../tables/platform_tables.dart';

part 'dashboard_dao.g.dart';

/// Live clinical pipeline counts computed directly from local SQLite.
class DashboardMetrics {
  const DashboardMetrics({
    required this.totalPatients,
    required this.activeCases,
    required this.pendingAssessments,
    required this.pendingMeasurements,
    required this.inFabrication,
    required this.awaitingFitting,
    required this.completedCases,
  });

  static const DashboardMetrics empty = DashboardMetrics(
    totalPatients: 0,
    activeCases: 0,
    pendingAssessments: 0,
    pendingMeasurements: 0,
    inFabrication: 0,
    awaitingFitting: 0,
    completedCases: 0,
  );

  final int totalPatients;
  final int activeCases;
  final int pendingAssessments;
  final int pendingMeasurements;
  final int inFabrication;
  final int awaitingFitting;
  final int completedCases;
}

/// Live local synchronization queue health summary.
class SyncSummary {
  const SyncSummary({
    required this.pendingCount,
    required this.failedCount,
    required this.conflictCount,
    this.lastSyncedAt,
  });

  static const SyncSummary empty = SyncSummary(
    pendingCount: 0,
    failedCount: 0,
    conflictCount: 0,
  );

  final int pendingCount;
  final int failedCount;
  final int conflictCount;
  final DateTime? lastSyncedAt;
}

/// Lightweight search result item surfaced in the Dashboard global search.
class OverviewSearchResult {
  const OverviewSearchResult({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final String type; // 'patient' | 'case'
  final String title;
  final String subtitle;
}

/// Reactive read-only queries powering the offline Dashboard and diagnostics.
@DriftAccessor(
  tables: <Type>[Patients, Cases, AuditLogs, SyncOperations, SyncMetadata],
)
class DashboardDao extends DatabaseAccessor<AppDatabase>
    with _$DashboardDaoMixin {
  DashboardDao(super.db);

  static const String lastSyncedMetaKey = 'last_synced_at';

  /// Streams real pipeline metrics excluding soft-deleted records.
  Stream<DashboardMetrics> watchDashboardMetrics() {
    final Stream<List<Patient>> patientsStream =
        (select(patients)..where((t) => t.deletedAt.isNull())).watch();

    final Stream<List<Case>> casesStream =
        (select(cases)..where((t) => t.deletedAt.isNull())).watch();

    return _combineLatest2(patientsStream, casesStream, (
      List<Patient> activePatients,
      List<Case> allCases,
    ) {
      int active = 0;
      int pendingAssessments = 0;
      int pendingMeasurements = 0;
      int inFabrication = 0;
      int awaitingFitting = 0;
      int completed = 0;

      for (final Case c in allCases) {
        if (CaseStatus.completedValues.contains(c.status)) {
          completed++;
        } else {
          active++;
        }
        if (c.status == CaseStatus.registered.value ||
            c.status == CaseStatus.assessment.value) {
          pendingAssessments++;
        }
        if (c.status == CaseStatus.measurementsPending.value) {
          pendingMeasurements++;
        }
        if (c.status == CaseStatus.fabrication.value ||
            c.status == CaseStatus.castingScanning.value ||
            c.status == CaseStatus.design.value) {
          inFabrication++;
        }
        if (CaseStatus.awaitingFittingValues.contains(c.status)) {
          awaitingFitting++;
        }
      }

      return DashboardMetrics(
        totalPatients: activePatients.length,
        activeCases: active,
        pendingAssessments: pendingAssessments,
        pendingMeasurements: pendingMeasurements,
        inFabrication: inFabrication,
        awaitingFitting: awaitingFitting,
        completedCases: completed,
      );
    });
  }

  /// Streams most recently accessed (or updated) active patients.
  Stream<List<Patient>> watchRecentPatients({int limit = 6}) {
    final SimpleSelectStatement<$PatientsTable, Patient> query =
        select(patients)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($PatientsTable)>[
            (t) => OrderingTerm.desc(t.lastAccessedAt),
            (t) => OrderingTerm.desc(t.updatedAt),
          ])
          ..limit(limit);
    return query.watch();
  }

  /// Streams most recent audit log events.
  Stream<List<AuditLog>> watchRecentActivities({int limit = 8}) {
    final SimpleSelectStatement<$AuditLogsTable, AuditLog> query =
        select(auditLogs)
          ..orderBy(<OrderingTerm Function($AuditLogsTable)>[
            (t) => OrderingTerm.desc(t.createdAt),
          ])
          ..limit(limit);
    return query.watch();
  }

  /// Streams live counts of pending, failed, and conflicting sync operations.
  Stream<SyncSummary> watchSyncSummary() {
    final Stream<List<SyncOperation>> opsStream =
        (select(syncOperations)).watch();
    final Stream<SyncMetadataData?> metaStream =
        (select(syncMetadata)
          ..where((t) => t.key.equals(lastSyncedMetaKey))).watchSingleOrNull();

    return _combineLatest2(opsStream, metaStream, (
      List<SyncOperation> ops,
      SyncMetadataData? meta,
    ) {
      int pending = 0;
      int failed = 0;
      int conflict = 0;
      for (final SyncOperation op in ops) {
        if (op.syncState == SyncOperationState.pending.value ||
            op.syncState == SyncOperationState.inProgress.value) {
          pending++;
        } else if (op.syncState == SyncOperationState.failed.value) {
          failed++;
        } else if (op.syncState == SyncOperationState.conflict.value) {
          conflict++;
        }
      }

      DateTime? lastSynced;
      if (meta?.valueText != null && meta!.valueText!.isNotEmpty) {
        lastSynced = DateTime.tryParse(meta.valueText!);
      }

      return SyncSummary(
        pendingCount: pending,
        failedCount: failed,
        conflictCount: conflict,
        lastSyncedAt: lastSynced,
      );
    });
  }

  /// Performs a live SQLite LIKE search across active patients and cases.
  Future<List<OverviewSearchResult>> searchOverview(
    String rawQuery, {
    int limit = 10,
  }) async {
    final String q = rawQuery.trim();
    if (q.isEmpty) return const <OverviewSearchResult>[];
    final String pattern = '%$q%';

    final List<Patient> matchedPatients =
        await (select(patients)
              ..where(
                (t) =>
                    t.deletedAt.isNull() &
                    (t.fullName.like(pattern) |
                        t.patientNumber.like(pattern) |
                        t.mobileNumber.like(pattern)),
              )
              ..limit(limit))
            .get();

    final List<Case> matchedCases =
        await (select(cases)
              ..where(
                (t) =>
                    t.deletedAt.isNull() &
                    (t.jobNumber.like(pattern) |
                        t.diagnosis.like(pattern) |
                        t.deviceNameSnapshot.like(pattern)),
              )
              ..limit(limit))
            .get();

    return <OverviewSearchResult>[
      ...matchedPatients.map(
        (p) => OverviewSearchResult(
          id: p.id,
          type: 'patient',
          title: p.fullName,
          subtitle: p.patientNumber,
        ),
      ),
      ...matchedCases.map(
        (c) => OverviewSearchResult(
          id: c.id,
          type: 'case',
          title: c.jobNumber,
          subtitle: c.deviceNameSnapshot ?? c.diagnosis ?? c.domain,
        ),
      ),
    ];
  }

  /// Reads the exact count of user tables in SQLite (used in diagnostics).
  Future<int> countTables() async {
    final QueryRow row =
        await customSelect(
          "SELECT COUNT(*) AS cnt FROM sqlite_master "
          "WHERE type = 'table' AND name NOT LIKE 'sqlite_%';",
        ).getSingle();
    return row.read<int>('cnt');
  }

  Stream<R> _combineLatest2<A, B, R>(
    Stream<A> streamA,
    Stream<B> streamB,
    R Function(A a, B b) combiner,
  ) {
    late Stream<R> result;
    result = Stream<R>.multi((controller) {
      bool hasA = false;
      bool hasB = false;
      late A latestA;
      late B latestB;

      void emitIfReady() {
        if (hasA && hasB && !controller.isClosed) {
          controller.add(combiner(latestA, latestB));
        }
      }

      final subA = streamA.listen((value) {
        latestA = value;
        hasA = true;
        emitIfReady();
      }, onError: controller.addError);

      final subB = streamB.listen((value) {
        latestB = value;
        hasB = true;
        emitIfReady();
      }, onError: controller.addError);

      controller.onCancel = () {
        unawaited(subA.cancel());
        unawaited(subB.cancel());
      };
    });
    return result;
  }
}
