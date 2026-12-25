import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/constants/clinical_constants.dart';
import '../../core/services/id_generator.dart';
import '../database.dart';
import '../tables/clinical_tables.dart';
import '../tables/core_tables.dart';
import '../tables/platform_tables.dart';
import 'patients_dao.dart' show PatientWorkspaceDefaults;

part 'documents_dao.g.dart';

/// Offline-first DAO for generated PDF reports and external documents (Phase 12).
@DriftAccessor(tables: <Type>[Cases, Documents, AuditLogs, SyncOperations])
class DocumentsDao extends DatabaseAccessor<AppDatabase>
    with _$DocumentsDaoMixin {
  DocumentsDao(super.db, {IdGenerator? idGenerator})
    : _idGenerator = idGenerator ?? IdGenerator();

  final IdGenerator _idGenerator;

  Stream<List<Document>> watchCaseDocuments(String caseId) {
    return (select(documents)
          ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($DocumentsTable)>[
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  Future<Document> saveGeneratedDocumentAtomic({
    required String patientId,
    required String caseId,
    required String documentType,
    required String title,
    required String localPath,
    required String sha256Checksum,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction(() async {
      final Case c =
          await (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();
      await into(documents).insert(
        DocumentsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          patientId: patientId,
          caseId: Value<String?>(caseId),
          documentType: documentType,
          title: title,
          localPath: Value<String?>(localPath),
          sha256Checksum: Value<String?>(sha256Checksum),
          mimeType: const Value<String>('application/pdf'),
          generatedBy: Value<String?>(actorId),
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
          entityType: 'documents',
          entityId: id,
          action: 'generate_pdf',
          summary: 'Generated offline PDF: $title',
          diffJson: Value<String?>(
            jsonEncode(<String, Object?>{
              'documentType': documentType,
              'sha256Checksum': sha256Checksum,
            }),
          ),
          createdAt: Value<DateTime>(now),
        ),
      );
      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'documents:$id:create:${_idGenerator.newUuid()}',
          entityType: 'documents',
          entityId: id,
          operationType: 'insert',
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{
              'caseId': caseId,
              'documentType': documentType,
              'sha256Checksum': sha256Checksum,
            }),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      return (select(documents)..where((t) => t.id.equals(id))).getSingle();
    });
  }
}
