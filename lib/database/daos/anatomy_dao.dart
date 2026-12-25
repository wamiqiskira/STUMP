import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/constants/clinical_constants.dart';
import '../../core/services/id_generator.dart';
import '../../features/anatomy/data/anatomical_landmarks_seed.dart';
import '../../features/anatomy/domain/anatomy_models.dart';
import '../database.dart';
import '../tables/clinical_tables.dart';
import '../tables/core_tables.dart';
import '../tables/platform_tables.dart';
import 'patients_dao.dart' show PatientWorkspaceDefaults;

part 'anatomy_dao.g.dart';

/// Offline-first DAO for 3D anatomical landmarks and case-linked annotations (Phase 7).
@DriftAccessor(
  tables: <Type>[
    Cases,
    AnatomicalLandmarks,
    AnatomicalAnnotations,
    AuditLogs,
    SyncOperations,
  ],
)
class AnatomyDao extends DatabaseAccessor<AppDatabase> with _$AnatomyDaoMixin {
  AnatomyDao(super.db, {IdGenerator? idGenerator})
    : _idGenerator = idGenerator ?? IdGenerator();

  final IdGenerator _idGenerator;

  /// Idempotently seeds the standard CC0 anatomical landmark library.
  Future<void> ensureStandardLandmarksSeeded() async {
    final DateTime now = DateTime.now().toUtc();
    await batch((Batch b) {
      for (final SeedAnatomicalLandmark lm
          in AnatomicalLandmarksSeed.landmarks) {
        b.insert(
          anatomicalLandmarks,
          AnatomicalLandmarksCompanion.insert(
            id: lm.id,
            modelId: lm.modelId,
            code: lm.code,
            label: lm.label,
            anatomicalRegion: lm.anatomicalRegion,
            laterality: Value<String>(lm.laterality),
            posX: lm.position.x,
            posY: lm.position.y,
            posZ: lm.position.z,
            isCustom: const Value<bool>(false),
            notes: Value<String?>(lm.notes),
            syncState: const Value<String>('synced'),
            createdAt: Value<DateTime>(now),
            updatedAt: Value<DateTime>(now),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });
  }

  Stream<List<AnatomicalLandmark>> watchLandmarksForModel(String modelId) {
    return (select(anatomicalLandmarks)
          ..where((t) => t.modelId.equals(modelId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($AnatomicalLandmarksTable)>[
            (t) => OrderingTerm.asc(t.isCustom),
            (t) => OrderingTerm.asc(t.code),
          ]))
        .watch();
  }

  Future<List<AnatomicalLandmark>> getLandmarksForModel(String modelId) {
    return (select(anatomicalLandmarks)
          ..where((t) => t.modelId.equals(modelId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($AnatomicalLandmarksTable)>[
            (t) => OrderingTerm.asc(t.isCustom),
            (t) => OrderingTerm.asc(t.code),
          ]))
        .get();
  }

  Future<AnatomicalLandmark> createCustomLandmarkAtomic({
    required String clinicId,
    required String? patientId,
    required String modelId,
    required String code,
    required String label,
    required String anatomicalRegion,
    required String laterality,
    required Vec3 position,
    String? notes,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<AnatomicalLandmark>(() async {
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();
      await into(anatomicalLandmarks).insert(
        AnatomicalLandmarksCompanion.insert(
          id: id,
          clinicId: Value<String?>(clinicId),
          patientId: Value<String?>(patientId),
          modelId: modelId,
          code: code.trim().toUpperCase(),
          label: label.trim(),
          anatomicalRegion: anatomicalRegion,
          laterality: Value<String>(laterality),
          posX: position.x,
          posY: position.y,
          posZ: position.z,
          isCustom: const Value<bool>(true),
          notes: Value<String?>(
            (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _recordAuditAndSync(
        clinicId: clinicId,
        actorId: actorId,
        entityType: 'anatomical_landmarks',
        entityId: id,
        action: 'create',
        summary: 'Placed custom landmark ${code.trim().toUpperCase()}',
        payload: <String, Object?>{
          'modelId': modelId,
          'code': code.trim().toUpperCase(),
          'label': label.trim(),
          'position': position.toJson(),
        },
        now: now,
      );
      return (select(anatomicalLandmarks)
        ..where((t) => t.id.equals(id))).getSingle();
    });
  }

  Future<void> renameCustomLandmarkAtomic({
    required String landmarkId,
    required String newLabel,
    String? newNotes,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    await transaction<void>(() async {
      final AnatomicalLandmark existing =
          await (select(anatomicalLandmarks)
            ..where((t) => t.id.equals(landmarkId))).getSingle();
      if (!existing.isCustom) return;
      final DateTime now = DateTime.now().toUtc();
      await (update(anatomicalLandmarks)
        ..where((t) => t.id.equals(landmarkId))).write(
        AnatomicalLandmarksCompanion(
          label: Value<String>(newLabel.trim()),
          notes: Value<String?>(
            (newNotes == null || newNotes.trim().isEmpty)
                ? null
                : newNotes.trim(),
          ),
          revision: Value<int>(existing.revision + 1),
          syncState: Value<String>(SyncOperationState.pending.value),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _recordAuditAndSync(
        clinicId: existing.clinicId ?? PatientWorkspaceDefaults.defaultClinicId,
        actorId: actorId,
        entityType: 'anatomical_landmarks',
        entityId: landmarkId,
        action: 'update',
        summary: 'Renamed custom landmark to ${newLabel.trim()}',
        payload: <String, Object?>{'label': newLabel.trim(), 'notes': newNotes},
        now: now,
      );
    });
  }

  Future<void> deleteCustomLandmarkAtomic(
    String landmarkId, {
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    await transaction<void>(() async {
      final AnatomicalLandmark existing =
          await (select(anatomicalLandmarks)
            ..where((t) => t.id.equals(landmarkId))).getSingle();
      if (!existing.isCustom) return;
      final DateTime now = DateTime.now().toUtc();
      await (update(anatomicalLandmarks)
        ..where((t) => t.id.equals(landmarkId))).write(
        AnatomicalLandmarksCompanion(
          deletedAt: Value<DateTime?>(now),
          revision: Value<int>(existing.revision + 1),
          syncState: Value<String>(SyncOperationState.pending.value),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _recordAuditAndSync(
        clinicId: existing.clinicId ?? PatientWorkspaceDefaults.defaultClinicId,
        actorId: actorId,
        entityType: 'anatomical_landmarks',
        entityId: landmarkId,
        action: 'delete',
        summary: 'Archived custom landmark ${existing.code}',
        payload: <String, Object?>{'deletedAt': now.toIso8601String()},
        now: now,
      );
    });
  }

  Stream<List<AnatomicalAnnotation>> watchCaseAnnotations(
    String caseId, {
    String? modelId,
  }) {
    return (select(anatomicalAnnotations)
          ..where((t) {
            final Expression<bool> base =
                t.caseId.equals(caseId) & t.deletedAt.isNull();
            return modelId == null ? base : base & t.modelId.equals(modelId);
          })
          ..orderBy(<OrderingTerm Function($AnatomicalAnnotationsTable)>[
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  Future<AnatomicalAnnotation> createAnnotationAtomic({
    required String caseId,
    required String modelId,
    required String annotationType, // point | line | path | plane
    required AnatomyAnnotationGeometry geometry,
    String? landmarkId,
    String? notes,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<AnatomicalAnnotation>(() async {
      final Case c =
          await (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();
      await into(anatomicalAnnotations).insert(
        AnatomicalAnnotationsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          caseId: caseId,
          landmarkId: Value<String?>(landmarkId),
          modelId: modelId,
          annotationType: annotationType,
          geometryJson: geometry.toJsonString(),
          notes: Value<String?>(
            (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
          ),
          authorId: Value<String?>(actorId),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _recordAuditAndSync(
        clinicId: c.clinicId,
        actorId: actorId,
        entityType: 'anatomical_annotations',
        entityId: id,
        action: 'create',
        summary: 'Added 3D $annotationType annotation on $modelId',
        payload: <String, Object?>{
          'caseId': caseId,
          'modelId': modelId,
          'annotationType': annotationType,
          'landmarkId': landmarkId,
        },
        now: now,
      );
      return (select(anatomicalAnnotations)
        ..where((t) => t.id.equals(id))).getSingle();
    });
  }

  Future<void> deleteAnnotationAtomic(
    String annotationId, {
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    await transaction<void>(() async {
      final AnatomicalAnnotation existing =
          await (select(anatomicalAnnotations)
            ..where((t) => t.id.equals(annotationId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      await (update(anatomicalAnnotations)
        ..where((t) => t.id.equals(annotationId))).write(
        AnatomicalAnnotationsCompanion(
          deletedAt: Value<DateTime?>(now),
          revision: Value<int>(existing.revision + 1),
          syncState: Value<String>(SyncOperationState.pending.value),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _recordAuditAndSync(
        clinicId: existing.clinicId,
        actorId: actorId,
        entityType: 'anatomical_annotations',
        entityId: annotationId,
        action: 'delete',
        summary: 'Archived 3D ${existing.annotationType} annotation',
        payload: <String, Object?>{'deletedAt': now.toIso8601String()},
        now: now,
      );
    });
  }

  Future<void> _recordAuditAndSync({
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
        operationType: action == 'delete' ? 'delete' : action,
        payloadJson: Value<String>(jsonEncode(payload)),
        syncState: Value<String>(SyncOperationState.pending.value),
        createdAt: Value<DateTime>(now),
        updatedAt: Value<DateTime>(now),
      ),
    );
  }
}
