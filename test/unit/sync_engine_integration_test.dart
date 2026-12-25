import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/app/environment.dart';
import 'package:po_clinical_studio/core/constants/clinical_constants.dart';
import 'package:po_clinical_studio/core/services/connectivity_service.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/features/cases/data/case_repository.dart';
import 'package:po_clinical_studio/features/cases/domain/case_form_data.dart';
import 'package:po_clinical_studio/features/patients/data/patient_repository.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';
import 'package:po_clinical_studio/features/photography/data/media_repository.dart';
import 'package:po_clinical_studio/features/photography/data/photo_storage_service.dart';
import 'package:po_clinical_studio/features/photography/domain/photo_models.dart';
import 'package:po_clinical_studio/sync/conflict_resolver.dart';
import 'package:po_clinical_studio/sync/sync_engine.dart';
import 'package:po_clinical_studio/sync/sync_queue.dart';
import 'package:po_clinical_studio/sync/sync_repository.dart';

class _FakeCloudTransport implements SyncRepository {
  final Map<String, int> seenKeys = <String, int>{};
  PushOutcome nextOutcome = PushOutcome.applied;
  bool allowMediaUpload = false;
  int pushedAttempts = 0;

  @override
  Future<List<PushOperationResult>> pushOperations(
    List<SyncOperation> operations, {
    required String clinicId,
    required String accessToken,
  }) async {
    final List<PushOperationResult> out = <PushOperationResult>[];
    for (final SyncOperation op in operations) {
      pushedAttempts++;
      if (nextOutcome == PushOutcome.conflict) {
        out.add(
          PushOperationResult(
            operationId: op.id,
            outcome: PushOutcome.conflict,
            remoteRevision: op.baseRevision + 2,
            remotePayloadJson: jsonEncode(<String, Object?>{
              'fullName': 'Remote Revised Name',
              'revision': op.baseRevision + 2,
            }),
          ),
        );
        continue;
      }
      if (nextOutcome == PushOutcome.failed) {
        out.add(
          PushOperationResult(
            operationId: op.id,
            outcome: PushOutcome.failed,
            errorMessage: 'Simulated 503 timeout',
          ),
        );
        continue;
      }
      if (seenKeys.containsKey(op.idempotencyKey)) {
        out.add(
          PushOperationResult(
            operationId: op.id,
            outcome: PushOutcome.duplicate,
            remoteRevision: seenKeys[op.idempotencyKey],
          ),
        );
      } else {
        seenKeys[op.idempotencyKey] = op.baseRevision + 1;
        out.add(
          PushOperationResult(
            operationId: op.id,
            outcome: PushOutcome.applied,
            remoteRevision: op.baseRevision + 1,
          ),
        );
      }
    }
    return out;
  }

  @override
  Future<PullBatch> pullChanges({
    required String clinicId,
    required String accessToken,
    DateTime? since,
  }) async {
    return PullBatch(
      changes: <Map<String, Object?>>[
        <String, Object?>{'id': 'remote-audit-1'},
      ],
      nextCursor: DateTime.utc(2026, 12, 25, 14, 0, 0),
    );
  }

  @override
  Future<String?> uploadMediaFile({
    required String bucket,
    required String storageKey,
    required String localPath,
    required String mimeType,
    required String accessToken,
  }) async {
    if (!allowMediaUpload) return null;
    return storageKey;
  }
}

class _MemStorage extends PhotoStorageService {
  @override
  Future<StoredMediaFile> storeOriginalBytes({
    required String patientId,
    required String photoId,
    required Uint8List bytes,
    String extension = '.jpg',
  }) async => StoredMediaFile(
    localPath: 'mem://$photoId$extension',
    sha256Checksum: computeSha256(bytes),
    byteLength: bytes.length,
  );
}

void main() {
  late AppDatabase db;
  late SyncQueue queue;
  late _FakeCloudTransport transport;
  late SyncEngine engine;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
    queue = SyncQueue(db);
    transport = _FakeCloudTransport();
    engine = SyncEngine(
      queue: queue,
      repository: transport,
      environment: const EnvironmentConfig(
        environment: AppEnvironment.staging,
        supabaseUrl: 'https://example.supabase.co',
        supabaseAnonKey: 'public-anon',
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'offline create -> push idempotency -> duplicate retry -> media retention',
    () async {
      final Patient p = await DriftPatientRepository(
        db.patientsDao,
      ).createPatient(const PatientFormData(fullName: 'Offline Sync Patient'));
      final Case c = await DriftCaseRepository(db.casesDao).createCase(
        CaseFormData(
          patientId: p.id,
          domain: 'orthotics',
          anatomicalRegion: 'lower_limb',
          laterality: 'left',
        ),
      );
      final Photograph photo = await DriftMediaRepository(
        db.mediaDao,
        storage: _MemStorage(),
      ).captureAndSavePhoto(
        patientId: p.id,
        caseId: c.id,
        category: PhotoCategory.anterior,
        bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
        filename: 'a.jpg',
      );

      // Offline stays queued
      final SyncResult offRes = await engine.syncNow(
        ConnectivityStatus.offline,
        clinicId: p.clinicId,
        accessToken: 'jwt',
      );
      expect(offRes.didSync, isFalse);

      // Reconnect: push succeeds, media upload fails -> photo stays local_only!
      final SyncResult r1 = await engine.syncNow(
        ConnectivityStatus.online,
        clinicId: p.clinicId,
        accessToken: 'jwt',
      );
      expect(r1.didSync, isTrue);
      expect(r1.appliedCount, greaterThan(0));
      expect(r1.uploadedMediaCount, 0);
      expect(
        (await db.mediaDao.getPhotoById(photo.id))!.uploadState,
        'local_only',
      );
      expect(await queue.getMetadata(SyncEngine.lastSyncCursorKey), isNotNull);

      // Simulate retry after network timeout: local row stays pending with same idempotency key.
      final String firstKey = transport.seenKeys.keys.first;
      await (db.update(db.syncOperations)
        ..where((t) => t.idempotencyKey.equals(firstKey))).write(
        const SyncOperationsCompanion(syncState: Value<String>('pending')),
      );
      transport.allowMediaUpload = true;
      final SyncResult r2 = await engine.syncNow(
        ConnectivityStatus.online,
        clinicId: p.clinicId,
        accessToken: 'jwt',
      );
      expect(r2.duplicateCount, 1);
      expect(r2.uploadedMediaCount, 1);
      expect(
        (await db.mediaDao.getPhotoById(photo.id))!.uploadState,
        'uploaded',
      );
    },
  );

  test(
    'detects revision conflict, computes field diff, and resolves with audit log',
    () async {
      final String opId = await queue.enqueue(
        entityType: 'patients',
        entityId: 'pat-conflict-1',
        operationType: 'update',
        baseRevision: 1,
        payloadJson: jsonEncode(<String, Object?>{
          'fullName': 'Local Updated Name',
          'revision': 2,
        }),
      );

      transport.nextOutcome = PushOutcome.conflict;
      final SyncResult res = await engine.syncNow(
        ConnectivityStatus.online,
        clinicId: 'local-default-clinic',
        accessToken: 'jwt',
      );
      expect(res.conflictCount, 1);

      final SyncOperation conflicted =
          await (db.select(db.syncOperations)
            ..where((t) => t.id.equals(opId))).getSingle();
      expect(conflicted.syncState, SyncOperationState.conflict.value);

      final parsed = SyncQueue.parseConflict(conflicted.lastError)!;
      final diffs = const ConflictResolver().computeFieldDiffs(
        localPayloadJson: conflicted.payloadJson,
        remotePayloadJson: parsed.remotePayloadJson,
      );
      expect(diffs.any((d) => d.field == 'fullName'), isTrue);

      await queue.resolveConflictKeepLocal(
        opId: opId,
        remoteRevision: parsed.remoteRevision,
        clinicId: 'local-default-clinic',
        actorId: 'local-default-clinician',
      );
      final SyncOperation resolved =
          await (db.select(db.syncOperations)
            ..where((t) => t.id.equals(opId))).getSingle();
      expect(resolved.syncState, SyncOperationState.pending.value);
      expect(resolved.baseRevision, parsed.remoteRevision);
    },
  );

  test('tracks failed operations and retries cleanly', () async {
    final String opId = await queue.enqueue(
      entityType: 'clinical_notes',
      entityId: 'note-1',
      operationType: 'insert',
      payloadJson: '{"body":"Test"}',
    );
    transport.nextOutcome = PushOutcome.failed;
    await engine.syncNow(
      ConnectivityStatus.online,
      clinicId: 'local-default-clinic',
      accessToken: 'jwt',
    );
    final SyncOperation failed =
        await (db.select(db.syncOperations)
          ..where((t) => t.id.equals(opId))).getSingle();
    expect(failed.syncState, SyncOperationState.failed.value);
    expect(failed.retryCount, 1);

    final int retried = await queue.retryFailedOperations();
    expect(retried, 1);
  });
}
