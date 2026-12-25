import '../app/environment.dart';
import '../core/services/connectivity_service.dart';
import '../database/database.dart';
import 'sync_queue.dart';
import 'sync_repository.dart';

/// User-facing status returned when a manual or automatic sync runs.
class SyncResult {
  const SyncResult({
    required this.message,
    required this.didSync,
    this.appliedCount = 0,
    this.duplicateCount = 0,
    this.conflictCount = 0,
    this.failedCount = 0,
    this.uploadedMediaCount = 0,
    this.pulledCount = 0,
  });

  final String message;
  final bool didSync;
  final int appliedCount;
  final int duplicateCount;
  final int conflictCount;
  final int failedCount;
  final int uploadedMediaCount;
  final int pulledCount;
}

/// Coordinates the 9-step offline-first push/pull synchronization lifecycle (Part 17.5).
class SyncEngine {
  SyncEngine({
    required SyncQueue queue,
    required SyncRepository repository,
    required EnvironmentConfig environment,
  }) : _queue = queue,
       _repository = repository,
       _environment = environment;

  static const String lastSyncCursorKey = 'last_synced_at';

  final SyncQueue _queue;
  final SyncRepository _repository;
  final EnvironmentConfig _environment;
  bool _isRunning = false;

  /// Attempts a safe, idempotent synchronization pass without risking local data.
  Future<SyncResult> syncNow(
    ConnectivityStatus connectivity, {
    String? clinicId,
    String? accessToken,
  }) async {
    if (_isRunning) {
      return const SyncResult(
        message: 'Synchronization already in progress.',
        didSync: false,
      );
    }

    // 1. Detect internet availability.
    if (connectivity == ConnectivityStatus.offline) {
      return const SyncResult(
        message: 'Offline — changes remain safely queued on this device.',
        didSync: false,
      );
    }

    if (!_environment.hasCloudBackend) {
      final int pending = (await _queue.getPendingOperations()).length;
      return SyncResult(
        message:
            'Local-only mode ($pending queued). Configure Supabase via --dart-define to sync.',
        didSync: false,
      );
    }

    // 2. Check authentication.
    if (clinicId == null ||
        clinicId.isEmpty ||
        accessToken == null ||
        accessToken.isEmpty) {
      return const SyncResult(
        message:
            'Sign in under Settings → Account to synchronize cloud records.',
        didSync: false,
      );
    }

    _isRunning = true;
    try {
      // 3. Upload pending changes with idempotency keys.
      final List<SyncOperation> pendingOps =
          await _queue.getPendingOperations();
      int applied = 0;
      int duplicates = 0;
      int conflicts = 0;
      int failed = 0;

      if (pendingOps.isNotEmpty) {
        final List<PushOperationResult> results = await _repository
            .pushOperations(
              pendingOps,
              clinicId: clinicId,
              accessToken: accessToken,
            );
        // 4 & 5. Validate server responses and mark states atomically.
        for (final PushOperationResult r in results) {
          switch (r.outcome) {
            case PushOutcome.applied:
              await _queue.markSynced(r.operationId);
              applied++;
            case PushOutcome.duplicate:
              await _queue.markSynced(r.operationId);
              duplicates++;
            case PushOutcome.conflict:
              await _queue.markConflict(
                opId: r.operationId,
                remoteRevision: r.remoteRevision ?? 1,
                remotePayloadJson: r.remotePayloadJson ?? '{}',
              );
              conflicts++;
            case PushOutcome.failed:
              await _queue.markFailed(
                r.operationId,
                r.errorMessage ?? 'Sync push failed',
              );
              failed++;
          }
        }
      }

      // 6. Upload pending media files separately (retaining local copy until verified).
      int uploadedMedia = 0;
      final List<Photograph> pendingPhotos =
          await _queue.getPendingMediaUploads();
      for (final Photograph photo in pendingPhotos) {
        if (photo.localPath == null) continue;
        final String key = '$clinicId/${photo.patientId}/${photo.id}.jpg';
        final String? verifiedKey = await _repository.uploadMediaFile(
          bucket: 'clinical-photos',
          storageKey: key,
          localPath: photo.localPath!,
          mimeType: photo.mimeType,
          accessToken: accessToken,
        );
        if (verifiedKey != null) {
          await _queue.markPhotoUploaded(
            photoId: photo.id,
            storageKey: verifiedKey,
          );
          uploadedMedia++;
        }
      }

      // 7 & 8. Pull remote changes since last cursor & update sync metadata.
      final String? rawSince = await _queue.getMetadata(lastSyncCursorKey);
      final DateTime? since =
          rawSince != null ? DateTime.tryParse(rawSince) : null;
      final PullBatch pull = await _repository.pullChanges(
        clinicId: clinicId,
        accessToken: accessToken,
        since: since,
      );
      if (pull.nextCursor != null) {
        await _queue.setMetadata(
          lastSyncCursorKey,
          pull.nextCursor!.toUtc().toIso8601String(),
        );
      }

      // 9. Return updated sync status summary.
      final String summary =
          'Synced: $applied applied, $duplicates already synced, '
          '$conflicts conflict(s), $failed failed, $uploadedMedia photo(s) uploaded.';
      return SyncResult(
        message: summary,
        didSync: true,
        appliedCount: applied,
        duplicateCount: duplicates,
        conflictCount: conflicts,
        failedCount: failed,
        uploadedMediaCount: uploadedMedia,
        pulledCount: pull.changes.length,
      );
    } finally {
      _isRunning = false;
    }
  }
}
