import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/environment.dart';
import '../../database/daos/dashboard_dao.dart';
import '../../database/database_provider.dart';
import '../../sync/sync_engine.dart';
import '../../sync/sync_queue.dart';
import '../../sync/sync_repository.dart';

/// Build-time runtime configuration provider (zero hardcoded secrets).
final Provider<EnvironmentConfig> environmentConfigProvider =
    Provider<EnvironmentConfig>(
      (Ref ref) => EnvironmentConfig.fromDartDefines(),
    );

/// Local outbox sync queue provider.
final Provider<SyncQueue> syncQueueProvider = Provider<SyncQueue>((Ref ref) {
  return SyncQueue(ref.watch(appDatabaseProvider));
});

/// Remote sync repository provider (local-only until Phase 8).
final Provider<SyncRepository> syncRepositoryProvider =
    Provider<SyncRepository>((Ref ref) => const LocalOnlySyncRepository());

/// Sync orchestrator provider.
final Provider<SyncEngine> syncEngineProvider = Provider<SyncEngine>((Ref ref) {
  return SyncEngine(
    queue: ref.watch(syncQueueProvider),
    repository: ref.watch(syncRepositoryProvider),
    environment: ref.watch(environmentConfigProvider),
  );
});

/// Reactive sync summary stream (pending / failed / conflict counts).
final StreamProvider<SyncSummary> syncSummaryProvider =
    StreamProvider<SyncSummary>((Ref ref) {
      return ref.watch(appDatabaseProvider).dashboardDao.watchSyncSummary();
    });
