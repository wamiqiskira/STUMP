import '../database/database.dart';

/// Abstract remote transport implemented by Supabase in Phase 8–9.
abstract interface class SyncRepository {
  Future<void> pushOperations(List<SyncOperation> operations);
  Future<DateTime?> pullChanges({DateTime? since});
}

/// Offline-only implementation active until Supabase backend is configured.
class LocalOnlySyncRepository implements SyncRepository {
  const LocalOnlySyncRepository();

  @override
  Future<void> pushOperations(List<SyncOperation> operations) async {
    // Intentionally no-op in Phase 0–1 (records remain safely queued locally).
  }

  @override
  Future<DateTime?> pullChanges({DateTime? since}) async => null;
}
