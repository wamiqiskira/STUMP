import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../database/daos/dashboard_dao.dart';
import '../../shared/themes/app_colors.dart';
import '../../shared/themes/app_typography.dart';
import '../services/app_providers.dart';

/// Displays live pending synchronization operation count from SQLite.
class SyncStatusBadge extends ConsumerWidget {
  const SyncStatusBadge({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<SyncSummary> syncAsync = ref.watch(syncSummaryProvider);
    final SyncSummary summary = syncAsync.valueOrNull ?? SyncSummary.empty;

    final int pending = summary.pendingCount;
    final int failed = summary.failedCount;
    final bool hasAttention = failed > 0 || summary.conflictCount > 0;

    final Color color =
        hasAttention
            ? AppColors.statusDanger
            : pending > 0
            ? AppColors.statusWarning
            : Theme.of(context).colorScheme.primary;

    final String label =
        failed > 0
            ? '$failed failed'
            : pending > 0
            ? '$pending pending'
            : '0 pending';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              hasAttention
                  ? Icons.sync_problem_rounded
                  : pending > 0
                  ? Icons.sync_rounded
                  : Icons.check_circle_outline_rounded,
              size: 15,
              color: color,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: color,
                fontFeatures: AppTypography.tabularFigures,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
