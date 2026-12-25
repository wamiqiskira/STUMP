import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/constants/clinical_constants.dart';
import '../../core/services/id_generator.dart';
import '../../features/photography/domain/photo_models.dart';
import '../database.dart';
import '../tables/clinical_tables.dart';
import '../tables/core_tables.dart';
import '../tables/platform_tables.dart';
import 'patients_dao.dart' show PatientWorkspaceDefaults;

part 'media_dao.g.dart';

/// Offline-first DAO for clinical photographs and separate vector annotations (Phase 6).
@DriftAccessor(
  tables: <Type>[
    Cases,
    PatientConsents,
    Photographs,
    PhotoAnnotations,
    AuditLogs,
    SyncOperations,
  ],
)
class MediaDao extends DatabaseAccessor<AppDatabase> with _$MediaDaoMixin {
  MediaDao(super.db, {IdGenerator? idGenerator})
    : _idGenerator = idGenerator ?? IdGenerator();

  final IdGenerator _idGenerator;

  Stream<List<Photograph>> watchCasePhotos(String caseId) {
    return (select(photographs)
          ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($PhotographsTable)>[
            (t) => OrderingTerm.desc(t.capturedAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  Stream<List<Photograph>> watchPatientPhotos(String patientId) {
    return (select(photographs)
          ..where((t) => t.patientId.equals(patientId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($PhotographsTable)>[
            (t) => OrderingTerm.desc(t.capturedAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  Future<Photograph?> getPhotoById(String photoId) {
    return (select(photographs)..where(
      (t) => t.id.equals(photoId) & t.deletedAt.isNull(),
    )).getSingleOrNull();
  }

  Future<PatientConsent?> getActivePhotographyConsent(String patientId) {
    return (select(patientConsents)..where(
      (t) =>
          t.patientId.equals(patientId) &
          t.consentType.equals(ConsentType.photography.value) &
          t.granted.equals(true) &
          t.revokedAt.isNull(),
    )).getSingleOrNull();
  }

  Future<Photograph> savePhotoAtomic(
    NewPhotoInput input, {
    String? photoId,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<Photograph>(() async {
      final Case c =
          await (select(cases)
            ..where((t) => t.id.equals(input.caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String id = photoId ?? _idGenerator.newUuid();

      await into(photographs).insert(
        PhotographsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          patientId: input.patientId,
          caseId: c.id,
          visitId: Value<String?>(input.visitId),
          category: input.category.value,
          anatomicalRegion: Value<String?>(input.anatomicalRegion),
          laterality: Value<String?>(input.laterality),
          localPath: Value<String?>(input.localPath),
          sha256Checksum: Value<String?>(input.sha256Checksum),
          mimeType: Value<String>(input.mimeType),
          widthPx: Value<int?>(input.widthPx),
          heightPx: Value<int?>(input.heightPx),
          photographerId: Value<String?>(actorId),
          consentId: Value<String?>(input.consentId),
          capturedAt: Value<DateTime>(now),
          uploadState: const Value<String>('local_only'),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      await _recordAuditAndSync(
        clinicId: c.clinicId,
        actorId: actorId,
        entityType: 'photographs',
        entityId: id,
        action: 'create',
        summary: 'Captured ${input.category.label} clinical photo',
        payload: <String, Object?>{
          'caseId': c.id,
          'patientId': input.patientId,
          'category': input.category.value,
          'sha256Checksum': input.sha256Checksum,
          'consentId': input.consentId,
        },
        now: now,
      );

      return (select(photographs)..where((t) => t.id.equals(id))).getSingle();
    });
  }

  Future<void> updatePhotoCategoryAtomic({
    required String photoId,
    required PhotoCategory category,
    String? laterality,
    String? anatomicalRegion,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    await transaction<void>(() async {
      final Photograph existing =
          await (select(photographs)
            ..where((t) => t.id.equals(photoId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      await (update(photographs)..where((t) => t.id.equals(photoId))).write(
        PhotographsCompanion(
          category: Value<String>(category.value),
          laterality: Value<String?>(laterality),
          anatomicalRegion: Value<String?>(anatomicalRegion),
          revision: Value<int>(existing.revision + 1),
          syncState: Value<String>(SyncOperationState.pending.value),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _recordAuditAndSync(
        clinicId: existing.clinicId,
        actorId: actorId,
        entityType: 'photographs',
        entityId: photoId,
        action: 'update',
        summary: 'Updated photo metadata (${category.label})',
        payload: <String, Object?>{
          'category': category.value,
          'laterality': laterality,
          'anatomicalRegion': anatomicalRegion,
        },
        now: now,
      );
    });
  }

  Future<void> archivePhotoAtomic(
    String photoId, {
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    await transaction<void>(() async {
      final Photograph existing =
          await (select(photographs)
            ..where((t) => t.id.equals(photoId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      await (update(photographs)..where((t) => t.id.equals(photoId))).write(
        PhotographsCompanion(
          deletedAt: Value<DateTime?>(now),
          revision: Value<int>(existing.revision + 1),
          syncState: Value<String>(SyncOperationState.pending.value),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _recordAuditAndSync(
        clinicId: existing.clinicId,
        actorId: actorId,
        entityType: 'photographs',
        entityId: photoId,
        action: 'delete',
        summary:
            'Archived ${PhotoCategory.fromValue(existing.category).label} photo',
        payload: <String, Object?>{'deletedAt': now.toIso8601String()},
        now: now,
      );
    });
  }

  Stream<PhotoAnnotation?> watchLatestAnnotation(String photographId) {
    return (select(photoAnnotations)
          ..where(
            (t) => t.photographId.equals(photographId) & t.deletedAt.isNull(),
          )
          ..orderBy(<OrderingTerm Function($PhotoAnnotationsTable)>[
            (t) => OrderingTerm.desc(t.revision),
            (t) => OrderingTerm.desc(t.rowId),
          ])
          ..limit(1))
        .watchSingleOrNull();
  }

  Future<PhotoAnnotation?> getLatestAnnotation(String photographId) {
    return (select(photoAnnotations)
          ..where(
            (t) => t.photographId.equals(photographId) & t.deletedAt.isNull(),
          )
          ..orderBy(<OrderingTerm Function($PhotoAnnotationsTable)>[
            (t) => OrderingTerm.desc(t.revision),
            (t) => OrderingTerm.desc(t.rowId),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Saves editable vector annotation layer without ever modifying the original photo.
  Future<PhotoAnnotation> saveAnnotationAtomic({
    required String photographId,
    required String layersJson,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<PhotoAnnotation>(() async {
      final Photograph photo =
          await (select(photographs)
            ..where((t) => t.id.equals(photographId))).getSingle();
      final PhotoAnnotation? existing = await getLatestAnnotation(photographId);
      final DateTime now = DateTime.now().toUtc();

      if (existing == null) {
        final String id = _idGenerator.newUuid();
        await into(photoAnnotations).insert(
          PhotoAnnotationsCompanion.insert(
            id: id,
            clinicId: photo.clinicId,
            photographId: photographId,
            authorId: Value<String?>(actorId),
            layersJson: Value<String>(layersJson),
            revision: const Value<int>(1),
            syncState: Value<String>(SyncOperationState.pending.value),
            createdAt: Value<DateTime>(now),
            updatedAt: Value<DateTime>(now),
          ),
        );
        await _recordAuditAndSync(
          clinicId: photo.clinicId,
          actorId: actorId,
          entityType: 'photo_annotations',
          entityId: id,
          action: 'create',
          summary: 'Saved initial annotation layer on photo',
          payload: <String, Object?>{
            'photographId': photographId,
            'revision': 1,
          },
          now: now,
        );
        return (select(photoAnnotations)
          ..where((t) => t.id.equals(id))).getSingle();
      } else {
        final int nextRev = existing.revision + 1;
        await (update(photoAnnotations)
          ..where((t) => t.id.equals(existing.id))).write(
          PhotoAnnotationsCompanion(
            layersJson: Value<String>(layersJson),
            authorId: Value<String?>(actorId),
            revision: Value<int>(nextRev),
            syncState: Value<String>(SyncOperationState.pending.value),
            updatedAt: Value<DateTime>(now),
          ),
        );
        await _recordAuditAndSync(
          clinicId: photo.clinicId,
          actorId: actorId,
          entityType: 'photo_annotations',
          entityId: existing.id,
          action: 'update',
          summary: 'Updated photo annotation layer (v$nextRev)',
          payload: <String, Object?>{
            'photographId': photographId,
            'revision': nextRev,
          },
          now: now,
        );
        return (select(photoAnnotations)
          ..where((t) => t.id.equals(existing.id))).getSingle();
      }
    });
  }

  Future<int> countAnnotationsForPhoto(String photographId) async {
    final PhotoAnnotation? ann = await getLatestAnnotation(photographId);
    if (ann == null) return 0;
    return PhotoAnnotationHistory.fromLayersJson(
      ann.layersJson,
    ).elements.length;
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
