import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../core/widgets/offline_status_banner.dart';
import '../../../database/daos/dashboard_dao.dart';
import '../../../database/database.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import '../../../sync/conflict_resolver.dart';
import '../../../sync/sync_queue.dart';
import '../../authentication/domain/auth_models.dart';
import '../../authentication/presentation/auth_providers.dart';

/// Offline synchronization queue & manual conflict resolution studio (Part 17).
class SyncCenterScreen extends ConsumerStatefulWidget {
  const SyncCenterScreen({super.key});

  @override
  ConsumerState<SyncCenterScreen> createState() => _SyncCenterScreenState();
}

class _SyncCenterScreenState extends ConsumerState<SyncCenterScreen> {
  String? _filterState;
  bool _isSyncing = false;

  Future<void> _syncNow() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    try {
      final ConnectivityStatus conn =
          ref.read(connectivityStatusProvider).valueOrNull ??
          ConnectivityStatus.offline;
      final AuthSession? session = ref.read(authSessionProvider).valueOrNull;
      final result = await ref
          .read(syncEngineProvider)
          .syncNow(
            conn,
            clinicId: session?.clinicId,
            accessToken: session?.accessToken,
          );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result.message)));
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _retryFailed() async {
    final int count = await ref.read(syncQueueProvider).retryFailedOperations();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Moved $count failed item(s) back to pending.')),
      );
    }
  }

  Future<void> _openConflictDialog(SyncOperation op) async {
    final parsed = SyncQueue.parseConflict(op.lastError);
    if (parsed == null) return;
    final List<FieldConflictDiff> diffs = const ConflictResolver()
        .computeFieldDiffs(
          localPayloadJson: op.payloadJson,
          remotePayloadJson: parsed.remotePayloadJson,
        );
    final AuthSession? session = ref.read(authSessionProvider).valueOrNull;

    final String? choice = await showDialog<String>(
      context: context,
      builder:
          (BuildContext ctx) => AlertDialog(
            title: Text('Resolve conflict • ${op.entityType}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Remote revision v${parsed.remoteRevision} conflicts with your '
                    'local dirty change (base v${op.baseRevision}). Clinical records '
                    'are never silently overwritten.',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  if (diffs.isEmpty)
                    const Text('Payload differs in metadata or revision only.')
                  else
                    ...diffs.map(
                      (FieldConflictDiff d) => Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          border: Border.all(color: Theme.of(ctx).dividerColor),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              d.field,
                              style: Theme.of(ctx).textTheme.labelMedium,
                            ),
                            const SizedBox(height: 4),
                            Text('Local: ${d.localValue}'),
                            Text(
                              'Remote: ${d.remoteValue}',
                              style: TextStyle(
                                color: Theme.of(ctx).colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop('remote'),
                child: const Text('Accept remote'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop('local'),
                child: const Text('Keep local (new rev)'),
              ),
            ],
          ),
    );

    if (choice == 'local') {
      await ref
          .read(syncQueueProvider)
          .resolveConflictKeepLocal(
            opId: op.id,
            remoteRevision: parsed.remoteRevision,
            clinicId: session?.clinicId,
            actorId: session?.userId,
          );
    } else if (choice == 'remote') {
      await ref
          .read(syncQueueProvider)
          .resolveConflictAcceptRemote(
            opId: op.id,
            clinicId: session?.clinicId,
            actorId: session?.userId,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SyncSummary summary =
        ref.watch(syncSummaryProvider).valueOrNull ?? SyncSummary.empty;
    final AsyncValue<List<SyncOperation>> opsAsync = ref.watch(
      syncOperationsProvider(_filterState),
    );
    final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm:ss');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync Center'),
        leading: IconButton(
          tooltip: 'Back to settings',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/settings'),
        ),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: OfflineStatusBanner(),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: ClinicalCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          'Pending: ${summary.pendingCount}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: AppColors.statusWarning,
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                        Text(
                          'Failed: ${summary.failedCount}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: AppColors.statusDanger,
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                        Text(
                          'Conflicts: ${summary.conflictCount}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: AppColors.statusDanger,
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        FilledButton.icon(
                          onPressed:
                              _isSyncing ? null : () => unawaited(_syncNow()),
                          icon: const Icon(Icons.sync_rounded, size: 18),
                          label: Text(_isSyncing ? 'Syncing...' : 'Sync now'),
                        ),
                        if (summary.failedCount > 0)
                          OutlinedButton.icon(
                            onPressed: () => unawaited(_retryFailed()),
                            icon: const Icon(Icons.replay_rounded, size: 18),
                            label: const Text('Retry failed'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: <Widget>[
                  for (final (String? key, String label)
                      in const <(String?, String)>[
                        (null, 'All'),
                        ('pending', 'Pending'),
                        ('failed', 'Failed'),
                        ('conflict', 'Conflicts'),
                        ('synced', 'Synced'),
                      ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text(label),
                        selected: _filterState == key,
                        onSelected: (_) => setState(() => _filterState = key),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: opsAsync.when(
                loading:
                    () => const ClinicalLoadingState(
                      label: 'Loading sync queue...',
                    ),
                error: (Object e, _) => Center(child: Text('Error: $e')),
                data: (List<SyncOperation> ops) {
                  if (ops.isEmpty) {
                    return const Center(
                      child: ClinicalEmptyState(
                        icon: Icons.cloud_done_outlined,
                        title: 'No matching sync operations',
                        message:
                            'All local mutations are queued here with UUID '
                            'idempotency keys before cloud upload.',
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: ops.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (BuildContext context, int i) {
                      final SyncOperation op = ops[i];
                      final bool isConflict =
                          op.syncState == SyncOperationState.conflict.value;
                      final bool isFailed =
                          op.syncState == SyncOperationState.failed.value;
                      final Color badgeColor =
                          isConflict || isFailed
                              ? AppColors.statusDanger
                              : op.syncState == SyncOperationState.synced.value
                              ? AppColors.statusSuccess
                              : AppColors.statusWarning;
                      return ClinicalCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${op.entityType} • ${op.operationType.toUpperCase()}',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${fmt.format(op.updatedAt.toLocal())} • retries: ${op.retryCount}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontFeatures:
                                          AppTypography.tabularFigures,
                                    ),
                                  ),
                                  if (op.lastError != null && !isConflict)
                                    Text(
                                      op.lastError!,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: AppColors.statusDanger,
                                          ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                ],
                              ),
                            ),
                            if (isConflict)
                              FilledButton.tonal(
                                onPressed:
                                    () => unawaited(_openConflictDialog(op)),
                                child: const Text('Resolve'),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  op.syncState,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: badgeColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
