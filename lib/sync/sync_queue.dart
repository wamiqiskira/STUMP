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

  /// Returns all pending operations in chronological FIFO order.
  Future<List<SyncOperation>> getPendingOperations({int limit = 50}) {
    return (_db.select(_db.syncOperations)
          ..where((t) => t.syncState.equals(SyncOperationState.pending.value))
          ..orderBy(<OrderingTerm Function($SyncOperationsTable)>[
            (t) => OrderingTerm.asc(t.createdAt),
          ])
          ..limit(limit))
        .get();
  }
}
