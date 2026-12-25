import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/constants/clinical_constants.dart';
import '../../core/services/id_generator.dart';
import '../../features/clinical_assessment/domain/clinical_doc_models.dart';
import '../database.dart';
import '../tables/clinical_tables.dart';
import '../tables/core_tables.dart';
import '../tables/platform_tables.dart';
import 'patients_dao.dart' show PatientWorkspaceDefaults;

part 'clinical_docs_dao.g.dart';

/// Offline-first DAO for Visits, Clinical Histories, Assessments, & Notes (Phase 5).
@DriftAccessor(
  tables: <Type>[
    Cases,
    Visits,
    ClinicalHistories,
    ClinicalAssessments,
    ClinicalNotes,
    AuditLogs,
    SyncOperations,
  ],
)
class ClinicalDocsDao extends DatabaseAccessor<AppDatabase>
    with _$ClinicalDocsDaoMixin {
  ClinicalDocsDao(super.db, {IdGenerator? idGenerator})
    : _idGenerator = idGenerator ?? IdGenerator();

  final IdGenerator _idGenerator;

  String? _cleanNullable(String? raw) {
    if (raw == null) return null;
    final String trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Map<String, String> _cleanMap(Map<String, String> input) {
    return <String, String>{
      for (final MapEntry<String, String> e in input.entries)
        if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
    };
  }

  Stream<List<Visit>> watchCaseVisits(String caseId) {
    return (select(visits)
          ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($VisitsTable)>[
            (t) => OrderingTerm.desc(t.visitDate),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  Future<Visit> createVisitAtomic(
    VisitInput input, {
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<Visit>(() async {
      final Case c =
          await (select(cases)
            ..where((t) => t.id.equals(input.caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();

      await into(visits).insert(
        VisitsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          caseId: c.id,
          patientId: input.patientId,
          clinicianId: Value<String?>(actorId),
          visitDate: Value<DateTime>((input.visitDate ?? now).toUtc()),
          visitType: input.visitType,
          summary: Value<String?>(_cleanNullable(input.summary)),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(c.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'visits',
          entityId: id,
          action: 'create',
          summary: 'Logged visit (${input.visitType}) for ${c.jobNumber}',
          createdAt: Value<DateTime>(now),
        ),
      );

      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'visits:$id:insert:r1',
          entityType: 'visits',
          entityId: id,
          operationType: 'insert',
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{
              'id': id,
              'case_id': c.id,
              'visit_type': input.visitType,
            }),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      return (select(visits)..where((t) => t.id.equals(id))).getSingle();
    });
  }

  Stream<List<ClinicalHistory>> watchCaseHistories(String caseId) {
    return (select(clinicalHistories)
          ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($ClinicalHistoriesTable)>[
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  Future<ClinicalHistory> saveHistoryAtomic(
    HistoryInput input, {
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<ClinicalHistory>(() async {
      final Case c =
          await (select(cases)
            ..where((t) => t.id.equals(input.caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String payload = jsonEncode(_cleanMap(input.fields));

      if (input.existingHistoryId != null &&
          input.existingHistoryId!.isNotEmpty) {
        final ClinicalHistory existing =
            await (select(
              clinicalHistories,
            )..where((t) => t.id.equals(input.existingHistoryId!))).getSingle();
        final int nextRev = existing.revision + 1;

        await (update(clinicalHistories)
          ..where((t) => t.id.equals(existing.id))).write(
          ClinicalHistoriesCompanion(
            structuredJson: Value<String>(payload),
            source: Value<String>(input.source),
            approvedBy: Value<String?>(
              input.approved ? actorId : existing.approvedBy,
            ),
            approvedAt: Value<DateTime?>(
              input.approved ? now : existing.approvedAt,
            ),
            revision: Value<int>(nextRev),
            syncState: Value<String>(SyncOperationState.pending.value),
            updatedAt: Value<DateTime>(now),
          ),
        );

        await into(auditLogs).insert(
          AuditLogsCompanion.insert(
            id: _idGenerator.newUuid(),
            clinicId: Value<String?>(c.clinicId),
            actorId: Value<String?>(actorId),
            entityType: 'clinical_histories',
            entityId: existing.id,
            action: 'update',
            summary: 'Updated clinical history for ${c.jobNumber}',
            diffJson: Value<String?>(
              jsonEncode(<String, Object?>{
                'previous_json': existing.structuredJson,
                'new_json': payload,
              }),
            ),
            createdAt: Value<DateTime>(now),
          ),
        );

        await into(syncOperations).insert(
          SyncOperationsCompanion.insert(
            id: _idGenerator.newUuid(),
            idempotencyKey:
                'clinical_histories:${existing.id}:update:r$nextRev',
            entityType: 'clinical_histories',
            entityId: existing.id,
            operationType: 'update',
            baseRevision: Value<int>(existing.revision),
            payloadJson: Value<String>(payload),
            syncState: Value<String>(SyncOperationState.pending.value),
            createdAt: Value<DateTime>(now),
            updatedAt: Value<DateTime>(now),
          ),
        );

        return (select(clinicalHistories)
          ..where((t) => t.id.equals(existing.id))).getSingle();
      }

      final String id = _idGenerator.newUuid();
      await into(clinicalHistories).insert(
        ClinicalHistoriesCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          patientId: input.patientId,
          caseId: Value<String?>(c.id),
          visitId: Value<String?>(_cleanNullable(input.visitId)),
          source: Value<String>(input.source),
          structuredJson: Value<String>(payload),
          recordedBy: Value<String?>(actorId),
          approvedBy: Value<String?>(input.approved ? actorId : null),
          approvedAt: Value<DateTime?>(input.approved ? now : null),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(c.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'clinical_histories',
          entityId: id,
          action: 'create',
          summary:
              'Recorded clinical history (${input.source}) for ${c.jobNumber}',
          createdAt: Value<DateTime>(now),
        ),
      );

      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'clinical_histories:$id:insert:r1',
          entityType: 'clinical_histories',
          entityId: id,
          operationType: 'insert',
          payloadJson: Value<String>(payload),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      return (select(clinicalHistories)
        ..where((t) => t.id.equals(id))).getSingle();
    });
  }

  Stream<List<ClinicalAssessment>> watchCaseAssessments(String caseId) {
    return (select(clinicalAssessments)
          ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($ClinicalAssessmentsTable)>[
            (t) => OrderingTerm.desc(t.updatedAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  Future<ClinicalAssessment> saveAssessmentAtomic(
    AssessmentInput input, {
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<ClinicalAssessment>(() async {
      final Case c =
          await (select(cases)
            ..where((t) => t.id.equals(input.caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String payload = jsonEncode(_cleanMap(input.findings));

      if (input.existingAssessmentId != null &&
          input.existingAssessmentId!.isNotEmpty) {
        final ClinicalAssessment existing =
            await (select(clinicalAssessments)..where(
              (t) => t.id.equals(input.existingAssessmentId!),
            )).getSingle();
        final int nextRev = existing.revision + 1;

        await (update(clinicalAssessments)
          ..where((t) => t.id.equals(existing.id))).write(
          ClinicalAssessmentsCompanion(
            findingsJson: Value<String>(payload),
            status: Value<String>(input.status),
            revision: Value<int>(nextRev),
            syncState: Value<String>(SyncOperationState.pending.value),
            updatedAt: Value<DateTime>(now),
          ),
        );

        await into(auditLogs).insert(
          AuditLogsCompanion.insert(
            id: _idGenerator.newUuid(),
            clinicId: Value<String?>(c.clinicId),
            actorId: Value<String?>(actorId),
            entityType: 'clinical_assessments',
            entityId: existing.id,
            action: 'update',
            summary:
                'Updated ${input.assessmentType} assessment for ${c.jobNumber}',
            diffJson: Value<String?>(
              jsonEncode(<String, Object?>{
                'previous_json': existing.findingsJson,
                'new_json': payload,
              }),
            ),
            createdAt: Value<DateTime>(now),
          ),
        );

        await into(syncOperations).insert(
          SyncOperationsCompanion.insert(
            id: _idGenerator.newUuid(),
            idempotencyKey:
                'clinical_assessments:${existing.id}:update:r$nextRev',
            entityType: 'clinical_assessments',
            entityId: existing.id,
            operationType: 'update',
            baseRevision: Value<int>(existing.revision),
            payloadJson: Value<String>(payload),
            syncState: Value<String>(SyncOperationState.pending.value),
            createdAt: Value<DateTime>(now),
            updatedAt: Value<DateTime>(now),
          ),
        );

        return (select(clinicalAssessments)
          ..where((t) => t.id.equals(existing.id))).getSingle();
      }

      final String id = _idGenerator.newUuid();
      await into(clinicalAssessments).insert(
        ClinicalAssessmentsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          caseId: c.id,
          visitId: Value<String?>(_cleanNullable(input.visitId)),
          clinicianId: Value<String?>(actorId),
          assessmentType: input.assessmentType,
          findingsJson: Value<String>(payload),
          status: Value<String>(input.status),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(c.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'clinical_assessments',
          entityId: id,
          action: 'create',
          summary:
              'Saved ${input.assessmentType} assessment for ${c.jobNumber}',
          createdAt: Value<DateTime>(now),
        ),
      );

      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'clinical_assessments:$id:insert:r1',
          entityType: 'clinical_assessments',
          entityId: id,
          operationType: 'insert',
          payloadJson: Value<String>(payload),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      return (select(clinicalAssessments)
        ..where((t) => t.id.equals(id))).getSingle();
    });
  }

  Stream<List<ClinicalNote>> watchCaseNotes(String caseId) {
    return (select(clinicalNotes)
          ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($ClinicalNotesTable)>[
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  /// Append-only revision trail for edits to a clinical note.
  Stream<List<AuditLog>> watchNoteRevisions(String noteId) {
    return (select(auditLogs)
          ..where(
            (t) =>
                t.entityType.equals('clinical_notes') &
                t.entityId.equals(noteId),
          )
          ..orderBy(<OrderingTerm Function($AuditLogsTable)>[
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  Future<ClinicalNote> saveNoteAtomic(
    ClinicalNoteInput input, {
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    final String body = input.body.trim();
    if (body.isEmpty) {
      throw ArgumentError('Clinical note body cannot be empty.');
    }

    return transaction<ClinicalNote>(() async {
      final Case c =
          await (select(cases)
            ..where((t) => t.id.equals(input.caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();

      if (input.existingNoteId != null && input.existingNoteId!.isNotEmpty) {
        final ClinicalNote existing =
            await (select(clinicalNotes)
              ..where((t) => t.id.equals(input.existingNoteId!))).getSingle();
        final int nextRev = existing.revision + 1;

        await (update(clinicalNotes)
          ..where((t) => t.id.equals(existing.id))).write(
          ClinicalNotesCompanion(
            body: Value<String>(body),
            noteType: Value<String>(input.noteType),
            revision: Value<int>(nextRev),
            syncState: Value<String>(SyncOperationState.pending.value),
            updatedAt: Value<DateTime>(now),
          ),
        );

        await into(auditLogs).insert(
          AuditLogsCompanion.insert(
            id: _idGenerator.newUuid(),
            clinicId: Value<String?>(c.clinicId),
            actorId: Value<String?>(actorId),
            entityType: 'clinical_notes',
            entityId: existing.id,
            action: 'update',
            summary: 'Edited clinical note (v$nextRev)',
            diffJson: Value<String?>(
              jsonEncode(<String, Object?>{
                'previous_body': existing.body,
                'new_body': body,
              }),
            ),
            createdAt: Value<DateTime>(now),
          ),
        );

        await into(syncOperations).insert(
          SyncOperationsCompanion.insert(
            id: _idGenerator.newUuid(),
            idempotencyKey: 'clinical_notes:${existing.id}:update:r$nextRev',
            entityType: 'clinical_notes',
            entityId: existing.id,
            operationType: 'update',
            baseRevision: Value<int>(existing.revision),
            payloadJson: Value<String>(
              jsonEncode(<String, Object?>{'id': existing.id, 'body': body}),
            ),
            syncState: Value<String>(SyncOperationState.pending.value),
            createdAt: Value<DateTime>(now),
            updatedAt: Value<DateTime>(now),
          ),
        );

        return (select(clinicalNotes)
          ..where((t) => t.id.equals(existing.id))).getSingle();
      }

      final String id = _idGenerator.newUuid();
      await into(clinicalNotes).insert(
        ClinicalNotesCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          caseId: c.id,
          visitId: Value<String?>(_cleanNullable(input.visitId)),
          authorId: Value<String?>(actorId),
          noteType: Value<String>(input.noteType),
          body: body,
          linkedEntityType: Value<String?>(
            _cleanNullable(input.linkedEntityType),
          ),
          linkedEntityId: Value<String?>(_cleanNullable(input.linkedEntityId)),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(c.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'clinical_notes',
          entityId: id,
          action: 'create',
          summary: 'Added ${input.noteType} note for ${c.jobNumber}',
          diffJson: Value<String?>(
            jsonEncode(<String, Object?>{'new_body': body}),
          ),
          createdAt: Value<DateTime>(now),
        ),
      );

      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'clinical_notes:$id:insert:r1',
          entityType: 'clinical_notes',
          entityId: id,
          operationType: 'insert',
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{'id': id, 'body': body}),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      return (select(clinicalNotes)..where((t) => t.id.equals(id))).getSingle();
    });
  }
}
