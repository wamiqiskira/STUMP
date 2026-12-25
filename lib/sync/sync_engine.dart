import '../app/environment.dart';
import '../core/services/connectivity_service.dart';
import 'sync_queue.dart';
import 'sync_repository.dart';

/// User-facing status returned when a manual or automatic sync runs.
class SyncResult {
  const SyncResult({required this.message, required this.didSync});

  final String message;
  final bool didSync;
}

/// Coordinates offline-first push/pull synchronization lifecycle.
class SyncEngine {
  SyncEngine({
    required SyncQueue queue,
    required SyncRepository repository,
    required EnvironmentConfig environment,
  }) : _queue = queue,
       _repository = repository,
       _environment = environment;

  final SyncQueue _queue;
  final SyncRepository _repository;
  final EnvironmentConfig _environment;

  /// Attempts a synchronization pass safely without risking local data.
  Future<SyncResult> syncNow(ConnectivityStatus connectivity) async {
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
            'Local-only mode ($pending queued). Cloud sync configures in Phase 8.',
        didSync: false,
      );
    }

    final pendingOps = await _queue.getPendingOperations();
    await _repository.pushOperations(pendingOps);
    await _repository.pullChanges();
    return const SyncResult(
      message: 'Synchronization check complete.',
      didSync: true,
    );
  }
}
