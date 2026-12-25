import 'dart:convert';

import 'package:drift/drift.dart';

import '../core/constants/clinical_constants.dart';
import '../core/services/id_generator.dart';
import '../database/database.dart';

/// Outbox queue storing every local mutation prior to cloud synchronization.
class SyncQueue {
  SyncQueue(this._db, {IdGenerator? idGenerator})
    : _idGenerator = idGenerator ?? IdGenerator();

  final AppDatabase _db;
  final IdGenerator _idGenerator;

  /// Enqueues an idempotent mutation operation into `sync_operations`.
  Future<String> enqueue({
    required String entityType,
    required String entityId,
    required String operationType,
    required String payloadJson,
    int baseRevision = 0,
    String? idempotencyKey,
  }) async {
    final String opId = _idGenerator.newUuid();
    final String key = idempotencyKey ?? '$entityType:$entityId:$opId';
    final DateTime now = DateTime.now().toUtc();

    await _db
        .into(_db.syncOperations)
        .insert(
          SyncOperationsCompanion.insert(
            id: opId,
            idempotencyKey: key,
            entityType: entityType,
            entityId: entityId,
            operationType: operationType,
            baseRevision: Value<int>(baseRevision),
            payloadJson: Value<String>(payloadJson),
            syncState: Value<String>(SyncOperationState.pending.value),
            createdAt: Value<DateTime>(now),
            updatedAt: Value<DateTime>(now),
          ),
        );
    return opId;
  }

  /// Watches the count of operations awaiting sync or retry.
  Stream<int> watchPendingCount() {
    final SimpleSelectStatement<$SyncOperationsTable, SyncOperation> query = _db
      .select(_db.syncOperations)..where(
      (t) =>
          t.syncState.equals(SyncOperationState.pending.value) |
          t.syncState.equals(SyncOperationState.inProgress.value),
    );
    return query.watch().map((rows) => rows.length);
  }

  /// Watches all sync operations ordered newest-first for the Sync Center.
  Stream<List<SyncOperation>> watchAllOperations({String? filterState}) {
    final SimpleSelectStatement<$SyncOperationsTable, SyncOperation> query = _db
        .select(_db.syncOperations);
    if (filterState != null && filterState.isNotEmpty) {
      query.where((t) => t.syncState.equals(filterState));
    }
    query.orderBy(<OrderingTerm Function($SyncOperationsTable)>[
      (t) => OrderingTerm.desc(t.updatedAt),
      (t) => OrderingTerm.desc(t.rowId),
    ]);
    return query.watch();
  }

  /// Returns all pending operations in chronological FIFO order.
  Future<List<SyncOperation>> getPendingOperations({int limit = 50}) {
    return (_db.select(_db.syncOperations)
          ..where((t) => t.syncState.equals(SyncOperationState.pending.value))
          ..orderBy(<OrderingTerm Function($SyncOperationsTable)>[
            (t) => OrderingTerm.asc(t.createdAt),
            (t) => OrderingTerm.asc(t.rowId),
          ])
          ..limit(limit))
        .get();
  }

  Future<void> markInProgress(String opId) async {
    await (_db.update(_db.syncOperations)
      ..where((t) => t.id.equals(opId))).write(
      SyncOperationsCompanion(
        syncState: Value<String>(SyncOperationState.inProgress.value),
        updatedAt: Value<DateTime>(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> markSynced(String opId) async {
    await (_db.update(_db.syncOperations)
      ..where((t) => t.id.equals(opId))).write(
      SyncOperationsCompanion(
        syncState: Value<String>(SyncOperationState.synced.value),
        lastError: const Value<String?>(null),
        updatedAt: Value<DateTime>(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> markFailed(String opId, String errorMessage) async {
    final SyncOperation? existing =
        await (_db.select(_db.syncOperations)
          ..where((t) => t.id.equals(opId))).getSingleOrNull();
    if (existing == null) return;
    await (_db.update(_db.syncOperations)
      ..where((t) => t.id.equals(opId))).write(
      SyncOperationsCompanion(
        syncState: Value<String>(SyncOperationState.failed.value),
        retryCount: Value<int>(existing.retryCount + 1),
        lastError: Value<String?>(errorMessage),
        updatedAt: Value<DateTime>(DateTime.now().toUtc()),
      ),
    );
  }

  /// Marks an operation as conflicted while preserving both local and remote versions.
  Future<void> markConflict({
    required String opId,
    required int remoteRevision,
    required String remotePayloadJson,
  }) async {
    final String conflictBundle = jsonEncode(<String, Object?>{
      'conflict': true,
      'remote_revision': remoteRevision,
      'remote_payload': remotePayloadJson,
    });
    await (_db.update(_db.syncOperations)
      ..where((t) => t.id.equals(opId))).write(
      SyncOperationsCompanion(
        syncState: Value<String>(SyncOperationState.conflict.value),
        lastError: Value<String?>(conflictBundle),
        updatedAt: Value<DateTime>(DateTime.now().toUtc()),
      ),
    );
  }

  /// Resolves a conflict by keeping the local payload as a new higher revision.
  Future<void> resolveConflictKeepLocal({
    required String opId,
    required int remoteRevision,
    String? clinicId,
    String? actorId,
  }) async {
    final SyncOperation? existing =
        await (_db.select(_db.syncOperations)
          ..where((t) => t.id.equals(opId))).getSingleOrNull();
    if (existing == null) return;
    final DateTime now = DateTime.now().toUtc();
    await _db.transaction(() async {
      await (_db.update(_db.syncOperations)
        ..where((t) => t.id.equals(opId))).write(
        SyncOperationsCompanion(
          baseRevision: Value<int>(remoteRevision),
          syncState: Value<String>(SyncOperationState.pending.value),
          lastError: const Value<String?>(null),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _db
          .into(_db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: _idGenerator.newUuid(),
              clinicId: Value<String?>(clinicId),
              actorId: Value<String?>(actorId),
              entityType: existing.entityType,
              entityId: existing.entityId,
              action: 'conflict_resolved_keep_local',
              summary:
                  'Resolved sync conflict by preserving local version as next revision',
              diffJson: Value<String?>(existing.lastError),
              createdAt: Value<DateTime>(now),
            ),
          );
    });
  }

  /// Resolves a conflict by accepting the remote server version (audited).
  Future<void> resolveConflictAcceptRemote({
    required String opId,
    String? clinicId,
    String? actorId,
  }) async {
    final SyncOperation? existing =
        await (_db.select(_db.syncOperations)
          ..where((t) => t.id.equals(opId))).getSingleOrNull();
    if (existing == null) return;
    final DateTime now = DateTime.now().toUtc();
    await _db.transaction(() async {
      await (_db.update(_db.syncOperations)
        ..where((t) => t.id.equals(opId))).write(
        SyncOperationsCompanion(
          syncState: Value<String>(SyncOperationState.synced.value),
          lastError: const Value<String?>(null),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _db
          .into(_db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: _idGenerator.newUuid(),
              clinicId: Value<String?>(clinicId),
              actorId: Value<String?>(actorId),
              entityType: existing.entityType,
              entityId: existing.entityId,
              action: 'conflict_resolved_accept_remote',
              summary: 'Resolved sync conflict by accepting remote version',
              diffJson: Value<String?>(existing.payloadJson),
              createdAt: Value<DateTime>(now),
            ),
          );
    });
  }

  /// Moves all failed operations back to pending for retry.
  Future<int> retryFailedOperations() async {
    final DateTime now = DateTime.now().toUtc();
    return (_db.update(
      _db.syncOperations,
    )..where((t) => t.syncState.equals(SyncOperationState.failed.value))).write(
      SyncOperationsCompanion(
        syncState: Value<String>(SyncOperationState.pending.value),
        updatedAt: Value<DateTime>(now),
      ),
    );
  }

  Future<String?> getMetadata(String key) async {
    final SyncMetadataData? row =
        await (_db.select(_db.syncMetadata)
          ..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.valueText;
  }

  Future<void> setMetadata(String key, String value) async {
    await _db
        .into(_db.syncMetadata)
        .insertOnConflictUpdate(
          SyncMetadataCompanion.insert(
            key: key,
            valueText: Value<String?>(value),
            updatedAt: Value<DateTime>(DateTime.now().toUtc()),
          ),
        );
  }

  /// Lists local clinical photographs still awaiting verified cloud upload.
  Future<List<Photograph>> getPendingMediaUploads() {
    return (_db.select(_db.photographs)..where(
      (t) => t.uploadState.equals('local_only') & t.deletedAt.isNull(),
    )).get();
  }

  Future<void> markPhotoUploaded({
    required String photoId,
    required String storageKey,
  }) async {
    await (_db.update(_db.photographs)
      ..where((t) => t.id.equals(photoId))).write(
      PhotographsCompanion(
        storageKey: Value<String?>(storageKey),
        uploadState: const Value<String>('uploaded'),
        updatedAt: Value<DateTime>(DateTime.now().toUtc()),
      ),
    );
  }

  /// Extracts preserved remote payload JSON & revision from a conflict record.
  static ({int remoteRevision, String remotePayloadJson})? parseConflict(
    String? lastError,
  ) {
    if (lastError == null || lastError.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(lastError);
      if (decoded is Map<String, Object?> && decoded['conflict'] == true) {
        return (
          remoteRevision: (decoded['remote_revision'] as num?)?.toInt() ?? 1,
          remotePayloadJson:
              (decoded['remote_payload'] as String?) ??
              jsonEncode(decoded['remote_payload']),
        );
      }
    } catch (_) {
      // not a conflict payload
    }
    return null;
  }
}
