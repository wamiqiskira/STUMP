import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/constants/clinical_constants.dart';
import '../../core/services/id_generator.dart';
import '../database.dart';
import '../tables/core_tables.dart';
import '../tables/platform_tables.dart';
import '../tables/workflow_tables.dart';
import 'patients_dao.dart' show PatientWorkspaceDefaults;

part 'fabrication_dao.g.dart';

/// Offline-first DAO covering all 7 fabrication & fitting lifecycle tables (Phase 11).
/// Every stage preserves historical records append-only.
@DriftAccessor(
  tables: <Type>[
    Cases,
    CastingRecords,
    ScanRecords,
    DesignRecords,
    FabricationRecords,
    FittingRecords,
    DeliveryRecords,
    FollowUps,
    AuditLogs,
    SyncOperations,
  ],
)
class FabricationDao extends DatabaseAccessor<AppDatabase>
    with _$FabricationDaoMixin {
  FabricationDao(super.db, {IdGenerator? idGenerator})
    : _idGenerator = idGenerator ?? IdGenerator();

  final IdGenerator _idGenerator;

  String? _clean(String? raw) {
    if (raw == null) return null;
    final String t = raw.trim();
    return t.isEmpty ? null : t;
  }

  // ---- Casting ----
  Stream<List<CastingRecord>> watchCastings(String caseId) =>
      (select(castingRecords)
            ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
            ..orderBy(<OrderingTerm Function($CastingRecordsTable)>[
              (t) => OrderingTerm.desc(t.castingDate),
              (t) => OrderingTerm.desc(t.rowId),
            ]))
          .watch();

  Future<CastingRecord> addCastingAtomic({
    required String caseId,
    String? method,
    String? patientPosition,
    String? materials,
    String? notes,
    DateTime? castingDate,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction(() async {
      final Case c =
          await (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();
      await into(castingRecords).insert(
        CastingRecordsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          caseId: caseId,
          castingDate: Value<DateTime>((castingDate ?? now).toUtc()),
          method: Value<String?>(_clean(method)),
          patientPosition: Value<String?>(_clean(patientPosition)),
          materials: Value<String?>(_clean(materials)),
          notes: Value<String?>(_clean(notes)),
          clinicianId: Value<String?>(actorId),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _audit(
        clinicId: c.clinicId,
        actorId: actorId,
        entityType: 'casting_records',
        entityId: id,
        action: 'create',
        summary: 'Recorded casting (${_clean(method) ?? 'standard'})',
        payload: <String, Object?>{'caseId': caseId, 'method': method},
        now: now,
      );
      return (select(castingRecords)
        ..where((t) => t.id.equals(id))).getSingle();
    });
  }

  // ---- Scanning (STL/OBJ metadata + SHA-256) ----
  Stream<List<ScanRecord>> watchScans(String caseId) =>
      (select(scanRecords)
            ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
            ..orderBy(<OrderingTerm Function($ScanRecordsTable)>[
              (t) => OrderingTerm.desc(t.scanDate),
              (t) => OrderingTerm.desc(t.rowId),
            ]))
          .watch();

  Future<ScanRecord> addScanAtomic({
    required String caseId,
    required String fileFormat, // stl | obj
    String? scannerInfo,
    String? anatomicalRegion,
    String? localPath,
    int? fileSizeBytes,
    String? sha256Checksum,
    String? notes,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction(() async {
      final Case c =
          await (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();
      final String fmt = fileFormat.toLowerCase() == 'obj' ? 'obj' : 'stl';
      await into(scanRecords).insert(
        ScanRecordsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          caseId: caseId,
          scanDate: Value<DateTime>(now),
          scannerInfo: Value<String?>(_clean(scannerInfo)),
          anatomicalRegion: Value<String?>(_clean(anatomicalRegion)),
          fileFormat: fmt,
          localPath: Value<String?>(_clean(localPath)),
          fileSizeBytes: Value<int?>(fileSizeBytes),
          sha256Checksum: Value<String?>(_clean(sha256Checksum)),
          notes: Value<String?>(_clean(notes)),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _audit(
        clinicId: c.clinicId,
        actorId: actorId,
        entityType: 'scan_records',
        entityId: id,
        action: 'create',
        summary: 'Attached 3D scan metadata (${fmt.toUpperCase()})',
        payload: <String, Object?>{
          'caseId': caseId,
          'fileFormat': fmt,
          'sha256Checksum': sha256Checksum,
        },
        now: now,
      );
      return (select(scanRecords)..where((t) => t.id.equals(id))).getSingle();
    });
  }

  // ---- Design (auto-incrementing version) ----
  Stream<List<DesignRecord>> watchDesigns(String caseId) =>
      (select(designRecords)
            ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
            ..orderBy(<OrderingTerm Function($DesignRecordsTable)>[
              (t) => OrderingTerm.desc(t.designVersion),
              (t) => OrderingTerm.desc(t.rowId),
            ]))
          .watch();

  Future<DesignRecord> addDesignAtomic({
    required String caseId,
    String? deviceDesign,
    String? material,
    List<String> components = const <String>[],
    String? suspension,
    String? alignmentNotes,
    String? rectificationNotes,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction(() async {
      final Case c =
          await (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
      final List<DesignRecord> existing =
          await (select(designRecords)
                ..where((t) => t.caseId.equals(caseId))
                ..orderBy(<OrderingTerm Function($DesignRecordsTable)>[
                  (t) => OrderingTerm.desc(t.designVersion),
                ])
                ..limit(1))
              .get();
      final int nextVersion =
          existing.isEmpty ? 1 : existing.first.designVersion + 1;
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();
      await into(designRecords).insert(
        DesignRecordsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          caseId: caseId,
          designVersion: Value<int>(nextVersion),
          deviceDesign: Value<String?>(_clean(deviceDesign)),
          material: Value<String?>(_clean(material)),
          componentsJson: Value<String>(jsonEncode(components)),
          suspension: Value<String?>(_clean(suspension)),
          alignmentNotes: Value<String?>(_clean(alignmentNotes)),
          rectificationNotes: Value<String?>(_clean(rectificationNotes)),
          authorId: Value<String?>(actorId),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _audit(
        clinicId: c.clinicId,
        actorId: actorId,
        entityType: 'design_records',
        entityId: id,
        action: 'create',
        summary: 'Saved design revision v$nextVersion',
        payload: <String, Object?>{
          'caseId': caseId,
          'designVersion': nextVersion,
        },
        now: now,
      );
      return (select(designRecords)..where((t) => t.id.equals(id))).getSingle();
    });
  }

  // ---- Fabrication ----
  Stream<List<FabricationRecord>> watchFabrications(String caseId) =>
      (select(fabricationRecords)
            ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
            ..orderBy(<OrderingTerm Function($FabricationRecordsTable)>[
              (t) => OrderingTerm.desc(t.createdAt),
              (t) => OrderingTerm.desc(t.rowId),
            ]))
          .watch();

  Future<FabricationRecord> addFabricationAtomic({
    required String caseId,
    String? materialsUsed,
    List<String> componentsUsed = const <String>[],
    String? instructions,
    Map<String, bool> qualityChecks = const <String, bool>{},
    String? remarks,
    bool markCompleted = false,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction(() async {
      final Case c =
          await (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();
      await into(fabricationRecords).insert(
        FabricationRecordsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          caseId: caseId,
          technicianId: Value<String?>(actorId),
          startedAt: Value<DateTime?>(now),
          completedAt: Value<DateTime?>(markCompleted ? now : null),
          materialsUsed: Value<String?>(_clean(materialsUsed)),
          componentsUsedJson: Value<String>(jsonEncode(componentsUsed)),
          instructions: Value<String?>(_clean(instructions)),
          qualityChecksJson: Value<String>(jsonEncode(qualityChecks)),
          remarks: Value<String?>(_clean(remarks)),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _audit(
        clinicId: c.clinicId,
        actorId: actorId,
        entityType: 'fabrication_records',
        entityId: id,
        action: 'create',
        summary:
            markCompleted
                ? 'Recorded completed fabrication stage'
                : 'Recorded fabrication progress',
        payload: <String, Object?>{
          'caseId': caseId,
          'completed': markCompleted,
        },
        now: now,
      );
      return (select(fabricationRecords)
        ..where((t) => t.id.equals(id))).getSingle();
    });
  }

  // ---- Trial & Fitting ----
  Stream<List<FittingRecord>> watchFittings(String caseId) =>
      (select(fittingRecords)
            ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
            ..orderBy(<OrderingTerm Function($FittingRecordsTable)>[
              (t) => OrderingTerm.desc(t.trialDate),
              (t) => OrderingTerm.desc(t.rowId),
            ]))
          .watch();

  Future<FittingRecord> addFittingAtomic({
    required String caseId,
    String? alignmentNotes,
    String? pressureAreas,
    int? comfortScore,
    String? gaitObservations,
    String? romNotes,
    String? patientFeedback,
    String? modifications,
    bool approve = false,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction(() async {
      final Case c =
          await (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();
      await into(fittingRecords).insert(
        FittingRecordsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          caseId: caseId,
          trialDate: Value<DateTime>(now),
          alignmentNotes: Value<String?>(_clean(alignmentNotes)),
          pressureAreas: Value<String?>(_clean(pressureAreas)),
          comfortScore: Value<int?>(comfortScore?.clamp(1, 10)),
          gaitObservations: Value<String?>(_clean(gaitObservations)),
          romNotes: Value<String?>(_clean(romNotes)),
          patientFeedback: Value<String?>(_clean(patientFeedback)),
          modifications: Value<String?>(_clean(modifications)),
          approvedBy: Value<String?>(approve ? actorId : null),
          approvedAt: Value<DateTime?>(approve ? now : null),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _audit(
        clinicId: c.clinicId,
        actorId: actorId,
        entityType: 'fitting_records',
        entityId: id,
        action: approve ? 'approve_fitting' : 'create',
        summary:
            approve
                ? 'Approved trial fitting (comfort ${comfortScore ?? '—'}/10)'
                : 'Recorded trial fitting observations',
        payload: <String, Object?>{
          'caseId': caseId,
          'comfortScore': comfortScore,
          'approved': approve,
        },
        now: now,
      );
      return (select(fittingRecords)
        ..where((t) => t.id.equals(id))).getSingle();
    });
  }

  // ---- Delivery ----
  Stream<List<DeliveryRecord>> watchDeliveries(String caseId) =>
      (select(deliveryRecords)
            ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
            ..orderBy(<OrderingTerm Function($DeliveryRecordsTable)>[
              (t) => OrderingTerm.desc(t.deliveryDate),
              (t) => OrderingTerm.desc(t.rowId),
            ]))
          .watch();

  Future<DeliveryRecord> addDeliveryAtomic({
    required String caseId,
    String? deviceSummary,
    String? patientEducation,
    String? wearingInstructions,
    String? maintenanceInstructions,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction(() async {
      final Case c =
          await (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();
      await into(deliveryRecords).insert(
        DeliveryRecordsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          caseId: caseId,
          deliveryDate: Value<DateTime>(now),
          deviceSummary: Value<String?>(_clean(deviceSummary)),
          patientEducation: Value<String?>(_clean(patientEducation)),
          wearingInstructions: Value<String?>(_clean(wearingInstructions)),
          maintenanceInstructions: Value<String?>(
            _clean(maintenanceInstructions),
          ),
          deliveredBy: Value<String?>(actorId),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _audit(
        clinicId: c.clinicId,
        actorId: actorId,
        entityType: 'delivery_records',
        entityId: id,
        action: 'create',
        summary: 'Recorded device delivery and patient education',
        payload: <String, Object?>{'caseId': caseId},
        now: now,
      );
      return (select(deliveryRecords)
        ..where((t) => t.id.equals(id))).getSingle();
    });
  }

  // ---- Follow-ups ----
  Stream<List<FollowUp>> watchFollowUps(String caseId) =>
      (select(followUps)
            ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
            ..orderBy(<OrderingTerm Function($FollowUpsTable)>[
              (t) => OrderingTerm.desc(t.scheduledDate),
              (t) => OrderingTerm.desc(t.rowId),
            ]))
          .watch();

  Future<FollowUp> addFollowUpAtomic({
    required String caseId,
    required String patientId,
    required DateTime scheduledDate,
    String? observations,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction(() async {
      final Case c =
          await (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();
      await into(followUps).insert(
        FollowUpsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          caseId: caseId,
          patientId: patientId,
          scheduledDate: scheduledDate.toUtc(),
          observations: Value<String?>(_clean(observations)),
          status: const Value<String>('scheduled'),
          clinicianId: Value<String?>(actorId),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _audit(
        clinicId: c.clinicId,
        actorId: actorId,
        entityType: 'follow_ups',
        entityId: id,
        action: 'create',
        summary: 'Scheduled follow-up visit',
        payload: <String, Object?>{
          'caseId': caseId,
          'scheduledDate': scheduledDate.toIso8601String(),
        },
        now: now,
      );
      return (select(followUps)..where((t) => t.id.equals(id))).getSingle();
    });
  }

  Future<void> completeFollowUpAtomic({
    required String followUpId,
    required String observations,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    final DateTime now = DateTime.now().toUtc();
    await (update(followUps)..where((t) => t.id.equals(followUpId))).write(
      FollowUpsCompanion(
        status: const Value<String>('completed'),
        completedDate: Value<DateTime?>(now),
        observations: Value<String?>(_clean(observations)),
        updatedAt: Value<DateTime>(now),
      ),
    );
  }

  Future<void> _audit({
    required String clinicId,
    required String? actorId,
    required String entityType,
    required String entityId,
    required String action,
    required String summary,
    required Map<String, Object?> payload,
    required DateTime now,
  }) async {
    await into(auditLogs).insert(
      AuditLogsCompanion.insert(
        id: _idGenerator.newUuid(),
        clinicId: Value<String?>(clinicId),
        actorId: Value<String?>(actorId),
        entityType: entityType,
        entityId: entityId,
        action: action,
        summary: summary,
        diffJson: Value<String?>(jsonEncode(payload)),
        createdAt: Value<DateTime>(now),
      ),
    );
    await into(syncOperations).insert(
      SyncOperationsCompanion.insert(
        id: _idGenerator.newUuid(),
        idempotencyKey:
            '$entityType:$entityId:$action:${_idGenerator.newUuid()}',
        entityType: entityType,
        entityId: entityId,
        operationType: action == 'approve_fitting' ? 'insert' : action,
        payloadJson: Value<String>(jsonEncode(payload)),
        syncState: Value<String>(SyncOperationState.pending.value),
        createdAt: Value<DateTime>(now),
        updatedAt: Value<DateTime>(now),
      ),
    );
  }
}
