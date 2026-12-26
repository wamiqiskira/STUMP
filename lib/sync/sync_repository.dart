import 'dart:io';

import 'package:dio/dio.dart';

import '../app/environment.dart';
import '../core/services/resilient_http_client.dart';
import '../database/database.dart';

/// Server response classification for an individual pushed mutation.
enum PushOutcome { applied, duplicate, conflict, failed }

class PushOperationResult {
  const PushOperationResult({
    required this.operationId,
    required this.outcome,
    this.remoteRevision,
    this.remotePayloadJson,
    this.errorMessage,
  });

  final String operationId;
  final PushOutcome outcome;
  final int? remoteRevision;
  final String? remotePayloadJson;
  final String? errorMessage;
}

class PullBatch {
  const PullBatch({required this.changes, required this.nextCursor});

  final List<Map<String, Object?>> changes;
  final DateTime? nextCursor;
}

/// Abstract remote transport implemented by Supabase in Phase 8–9.
abstract interface class SyncRepository {
  Future<List<PushOperationResult>> pushOperations(
    List<SyncOperation> operations, {
    required String clinicId,
    required String accessToken,
  });

  Future<PullBatch> pullChanges({
    required String clinicId,
    required String accessToken,
    DateTime? since,
  });

  Future<String?> uploadMediaFile({
    required String bucket,
    required String storageKey,
    required String localPath,
    required String mimeType,
    required String accessToken,
  });
}

/// Offline-only implementation active until Supabase backend is configured.
class LocalOnlySyncRepository implements SyncRepository {
  const LocalOnlySyncRepository();

  @override
  Future<List<PushOperationResult>> pushOperations(
    List<SyncOperation> operations, {
    required String clinicId,
    required String accessToken,
  }) async {
    return const <PushOperationResult>[];
  }

  @override
  Future<PullBatch> pullChanges({
    required String clinicId,
    required String accessToken,
    DateTime? since,
  }) async {
    return PullBatch(
      changes: const <Map<String, Object?>>[],
      nextCursor: since,
    );
  }

  @override
  Future<String?> uploadMediaFile({
    required String bucket,
    required String storageKey,
    required String localPath,
    required String mimeType,
    required String accessToken,
  }) async => null;
}

/// Concrete Supabase REST/RPC + Storage transport behind [SyncRepository].
class SupabaseSyncRepository implements SyncRepository {
  SupabaseSyncRepository({required EnvironmentConfig environment, Dio? dio})
    : _dio =
          dio ??
          ResilientHttpClient.createDio(
            baseUrl: environment.supabaseUrl,
            connectTimeout: const Duration(seconds: 20),
            receiveTimeout: const Duration(seconds: 20),
            headers: <String, Object?>{
              'apikey': environment.supabaseAnonKey,
              'Content-Type': 'application/json',
            },
          );

  final Dio _dio;

  @override
  Future<List<PushOperationResult>> pushOperations(
    List<SyncOperation> operations, {
    required String clinicId,
    required String accessToken,
  }) async {
    final List<PushOperationResult> results = <PushOperationResult>[];
    for (final SyncOperation op in operations) {
      try {
        final Response<Map<String, Object?>> res = await _dio
            .post<Map<String, Object?>>(
              '/rest/v1/rpc/sync_apply_operation',
              options: Options(
                headers: <String, String>{
                  'Authorization': 'Bearer $accessToken',
                },
              ),
              data: <String, Object?>{
                'p_idempotency_key': op.idempotencyKey,
                'p_clinic_id': clinicId,
                'p_entity_type': op.entityType,
                'p_entity_id': op.entityId,
                'p_operation_type': op.operationType,
                'p_base_revision': op.baseRevision,
                'p_payload': op.payloadJson,
              },
            );
        final Map<String, Object?> body = res.data ?? const {};
        final String status = (body['status'] as String?) ?? 'failed';
        switch (status) {
          case 'applied':
            results.add(
              PushOperationResult(
                operationId: op.id,
                outcome: PushOutcome.applied,
                remoteRevision: (body['remote_revision'] as num?)?.toInt(),
              ),
            );
          case 'duplicate':
            results.add(
              PushOperationResult(
                operationId: op.id,
                outcome: PushOutcome.duplicate,
                remoteRevision: (body['remote_revision'] as num?)?.toInt(),
              ),
            );
          case 'conflict':
            results.add(
              PushOperationResult(
                operationId: op.id,
                outcome: PushOutcome.conflict,
                remoteRevision: (body['remote_revision'] as num?)?.toInt(),
                remotePayloadJson: body['remote_payload']?.toString(),
              ),
            );
          default:
            results.add(
              PushOperationResult(
                operationId: op.id,
                outcome: PushOutcome.failed,
                errorMessage: 'Unexpected server sync status: $status',
              ),
            );
        }
      } on DioException catch (e) {
        results.add(
          PushOperationResult(
            operationId: op.id,
            outcome: PushOutcome.failed,
            errorMessage: e.message ?? 'Network failure during sync push',
          ),
        );
      }
    }
    return results;
  }

  @override
  Future<PullBatch> pullChanges({
    required String clinicId,
    required String accessToken,
    DateTime? since,
  }) async {
    final DateTime cursor = DateTime.now().toUtc();
    try {
      final Response<List<Object?>> res = await _dio.get<List<Object?>>(
        '/rest/v1/audit_logs',
        options: Options(
          headers: <String, String>{'Authorization': 'Bearer $accessToken'},
        ),
        queryParameters: <String, String>{
          'clinic_id': 'eq.$clinicId',
          if (since != null)
            'created_at': 'gt.${since.toUtc().toIso8601String()}',
          'order': 'created_at.asc',
          'limit': '200',
        },
      );
      final List<Map<String, Object?>> changes =
          (res.data ?? const <Object?>[])
              .whereType<Map<String, Object?>>()
              .toList();
      return PullBatch(changes: changes, nextCursor: cursor);
    } on DioException {
      return PullBatch(
        changes: const <Map<String, Object?>>[],
        nextCursor: since,
      );
    }
  }

  @override
  Future<String?> uploadMediaFile({
    required String bucket,
    required String storageKey,
    required String localPath,
    required String mimeType,
    required String accessToken,
  }) async {
    final File file = File(localPath);
    if (!await file.exists()) return null;
    try {
      final List<int> bytes = await file.readAsBytes();
      final Response<Object?> res = await _dio.post<Object?>(
        '/storage/v1/object/$bucket/$storageKey',
        data: Stream<List<int>>.fromIterable(<List<int>>[bytes]),
        options: Options(
          headers: <String, String>{
            'Authorization': 'Bearer $accessToken',
            'Content-Type': mimeType,
            'x-upsert': 'true',
          },
        ),
      );
      if (res.statusCode != null &&
          res.statusCode! >= 200 &&
          res.statusCode! < 300) {
        return storageKey;
      }
    } on DioException {
      return null;
    }
    return null;
  }
}
