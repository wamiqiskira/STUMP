import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/themes/app_colors.dart';
import '../services/connectivity_service.dart';

/// Compact online/offline indicator pill visible across primary workspaces.
class OfflineStatusBanner extends ConsumerWidget {
  const OfflineStatusBanner({super.key, this.expanded = false});

  final bool expanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ConnectivityStatus> statusAsync = ref.watch(
      connectivityStatusProvider,
    );
    final ConnectivityStatus status =
        statusAsync.valueOrNull ?? ConnectivityStatus.offline;
    final bool isOnline = status == ConnectivityStatus.online;

    final Color accent =
        isOnline ? AppColors.statusSuccess : AppColors.statusWarning;
    final String label =
        isOnline
            ? (expanded ? 'Online — ready' : 'Online')
            : (expanded ? 'Offline — saved locally' : 'Offline');
    final IconData icon =
        isOnline ? Icons.cloud_done_outlined : Icons.cloud_off_outlined;

    return Semantics(
      label: isOnline ? 'Network status online' : 'Network status offline',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: accent),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
