import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_error_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../core/widgets/offline_status_banner.dart';
import '../../../core/widgets/sync_status_badge.dart';
import '../../../database/daos/dashboard_dao.dart';
import '../../../database/database.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import 'dashboard_providers.dart';

/// Primary offline-first clinical workstation Dashboard (Part 4.4).
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isSyncing = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleSync() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    try {
      final ConnectivityStatus connectivity =
          ref.read(connectivityStatusProvider).valueOrNull ??
          ConnectivityStatus.offline;
      final result = await ref.read(syncEngineProvider).syncNow(connectivity);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  void _showModuleRoadmapSheet({
    required String title,
    required String phase,
    required String description,
  }) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext context) {
        final ThemeData theme = Theme.of(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    phase,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(title, style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(description, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool isWide = width >= 840;
    final bool showHeaderBadges = width < 1024;

    final AsyncValue<DashboardMetrics> metricsAsync = ref.watch(
      dashboardMetricsProvider,
    );
    final AsyncValue<List<Patient>> recentPatientsAsync = ref.watch(
      recentPatientsProvider,
    );
    final AsyncValue<List<AuditLog>> recentActivitiesAsync = ref.watch(
      recentActivitiesProvider,
    );
    final AsyncValue<SyncSummary> syncAsync = ref.watch(syncSummaryProvider);
    final String searchQuery = ref.watch(dashboardSearchQueryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(AppConstants.appName, style: theme.textTheme.titleLarge),
            Text('Clinical overview', style: theme.textTheme.bodySmall),
          ],
        ),
        actions: <Widget>[
          if (showHeaderBadges) ...<Widget>[
            const OfflineStatusBanner(),
            const SizedBox(width: 8),
            SyncStatusBadge(onTap: _handleSync),
            const SizedBox(width: 8),
          ] else ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: OutlinedButton.icon(
                onPressed: _isSyncing ? null : _handleSync,
                icon: Icon(
                  _isSyncing ? Icons.hourglass_top_rounded : Icons.sync_rounded,
                  size: 18,
                ),
                label: Text(_isSyncing ? 'Checking...' : 'Sync now'),
              ),
            ),
          ],
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 24 : 16,
            vertical: 16,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _buildSearchBar(theme, searchQuery),
                  const SizedBox(height: 18),
                  Text('Quick actions', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 10),
                  _buildQuickActions(context),
                  const SizedBox(height: 22),
                  Text('Case pipeline', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 10),
                  metricsAsync.when(
                    loading:
                        () => const ClinicalCard(
                          child: ClinicalLoadingState(
                            label: 'Reading live counts from local SQLite...',
                          ),
                        ),
                    error:
                        (Object error, _) => ClinicalErrorState(
                          title: 'Could not load dashboard metrics',
                          message: '$error',
                          onRetry:
                              () => ref.invalidate(dashboardMetricsProvider),
                        ),
                    data:
                        (DashboardMetrics metrics) =>
                            _buildMetricsGrid(context, metrics, width),
                  ),
                  const SizedBox(height: 22),
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          flex: 3,
                          child: _buildRecentPatientsCard(
                            context,
                            recentPatientsAsync,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: Column(
                            children: <Widget>[
                              _buildSyncStatusCard(context, syncAsync),
                              const SizedBox(height: 16),
                              _buildRecentActivityCard(
                                context,
                                recentActivitiesAsync,
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  else ...<Widget>[
                    _buildSyncStatusCard(context, syncAsync),
                    const SizedBox(height: 16),
                    _buildRecentPatientsCard(context, recentPatientsAsync),
                    const SizedBox(height: 16),
                    _buildRecentActivityCard(context, recentActivitiesAsync),
                  ],
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar(ThemeData theme, String searchQuery) {
    final AsyncValue<List<OverviewSearchResult>> resultsAsync = ref.watch(
      dashboardSearchResultsProvider,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextField(
          controller: _searchController,
          onChanged: (String value) {
            ref.read(dashboardSearchQueryProvider.notifier).setQuery(value);
          },
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search patients by name, ID, phone, or job number',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon:
                searchQuery.isEmpty
                    ? null
                    : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _searchController.clear();
                        ref.read(dashboardSearchQueryProvider.notifier).clear();
                      },
                    ),
          ),
        ),
        if (searchQuery.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          ClinicalCard(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            child: resultsAsync.when(
              loading:
                  () => const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('Searching local database...'),
                  ),
              error:
                  (Object err, _) => Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text('Search error: $err'),
                  ),
              data: (List<OverviewSearchResult> results) {
                if (results.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      'No local patients or cases match "$searchQuery".',
                      style: theme.textTheme.bodyMedium,
                    ),
                  );
                }
                return Column(
                  children:
                      results.map((OverviewSearchResult item) {
                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 6,
                          ),
                          leading: Icon(
                            item.type == 'patient'
                                ? Icons.person_outline_rounded
                                : Icons.assignment_outlined,
                            color: theme.colorScheme.primary,
                          ),
                          title: Text(
                            item.title,
                            style: theme.textTheme.bodyLarge,
                          ),
                          subtitle: Text(
                            item.subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontFeatures: AppTypography.tabularFigures,
                            ),
                          ),
                          onTap: () {
                            if (item.type == 'patient') {
                              context.go('/patients/${item.id}');
                            } else {
                              context.go('/cases/${item.id}');
                            }
                          },
                        );
                      }).toList(),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    final List<Widget> buttons = <Widget>[
      _QuickActionTile(
        icon: Icons.person_add_alt_1_rounded,
        label: 'Register patient',
        isPrimary: true,
        onTap: () => context.go('/patients/new'),
      ),
      _QuickActionTile(
        icon: Icons.add_box_outlined,
        label: 'Create case',
        onTap: () => context.go('/cases/new'),
      ),
      _QuickActionTile(
        icon: Icons.straighten_rounded,
        label: 'Add measurements',
        onTap:
            () => _showModuleRoadmapSheet(
              title: 'Universal Measurement Engine',
              phase: 'Scheduled for Phase 4',
              description:
                  'Guided measurement entry, bilateral comparisons, unit conversions, '
                  'and revision history will attach to patient cases in Phase 4.',
            ),
      ),
      _QuickActionTile(
        icon: Icons.mic_none_rounded,
        label: 'Record clinical history',
        onTap:
            () => _showModuleRoadmapSheet(
              title: 'Clinical History & AI Voice Assistant',
              phase: 'Scheduled for Phase 5 & Phase 10',
              description:
                  'Structured manual history forms arrive in Phase 5. Secure backend '
                  'AI voice interviews arrive in Phase 10.',
            ),
      ),
      _QuickActionTile(
        icon: Icons.photo_camera_outlined,
        label: 'Capture photograph',
        onTap:
            () => _showModuleRoadmapSheet(
              title: 'Clinical Photography & Annotation',
              phase: 'Scheduled for Phase 6',
              description:
                  'Categorized clinical photography with non-destructive vector '
                  'annotation layers arrives in Phase 6.',
            ),
      ),
    ];

    return Wrap(spacing: 10, runSpacing: 10, children: buttons);
  }

  Widget _buildMetricsGrid(
    BuildContext context,
    DashboardMetrics metrics,
    double width,
  ) {
    final int crossAxisCount =
        width >= 1120
            ? 4
            : width >= 720
            ? 3
            : 2;

    final List<_MetricItem> items = <_MetricItem>[
      _MetricItem(
        label: 'Total patients',
        value: metrics.totalPatients,
        icon: Icons.people_outline_rounded,
      ),
      _MetricItem(
        label: 'Active cases',
        value: metrics.activeCases,
        icon: Icons.assignment_outlined,
        accent: Theme.of(context).colorScheme.primary,
      ),
      _MetricItem(
        label: 'Pending assessments',
        value: metrics.pendingAssessments,
        icon: Icons.fact_check_outlined,
        accent: AppColors.statusWarning,
      ),
      _MetricItem(
        label: 'Pending measurements',
        value: metrics.pendingMeasurements,
        icon: Icons.straighten_outlined,
        accent: AppColors.statusWarning,
      ),
      _MetricItem(
        label: 'In fabrication',
        value: metrics.inFabrication,
        icon: Icons.build_outlined,
        accent: Theme.of(context).colorScheme.secondary,
      ),
      _MetricItem(
        label: 'Awaiting fitting',
        value: metrics.awaitingFitting,
        icon: Icons.accessibility_new_rounded,
        accent: AppColors.statusInfo,
      ),
      _MetricItem(
        label: 'Completed cases',
        value: metrics.completedCases,
        icon: Icons.task_alt_rounded,
        accent: AppColors.statusSuccess,
      ),
    ];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double spacing = 12;
        final double tileWidth =
            (constraints.maxWidth - (spacing * (crossAxisCount - 1))) /
            crossAxisCount;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children:
              items.map((_MetricItem item) {
                return SizedBox(
                  width: tileWidth,
                  child: _MetricCard(item: item),
                );
              }).toList(),
        );
      },
    );
  }

  Widget _buildRecentPatientsCard(
    BuildContext context,
    AsyncValue<List<Patient>> patientsAsync,
  ) {
    final ThemeData theme = Theme.of(context);
    return ClinicalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Recently accessed patients',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: () => context.go('/patients'),
                child: const Text('View all'),
              ),
            ],
          ),
          const Divider(height: 16),
          patientsAsync.when(
            loading:
                () => const ClinicalLoadingState(
                  label: 'Loading recent patients...',
                ),
            error:
                (Object err, _) => ClinicalErrorState(
                  title: 'Could not load patients',
                  message: '$err',
                ),
            data: (List<Patient> list) {
              if (list.isEmpty) {
                return ClinicalEmptyState(
                  icon: Icons.person_add_outlined,
                  title: 'No patients registered yet',
                  message:
                      'Patient records persist offline in local SQLite with '
                      'unique PO-YYYY-NNNNNN IDs, consents, and audit logs.',
                  actionLabel: 'Register patient',
                  onAction: () => context.go('/patients/new'),
                );
              }
              return Column(
                children:
                    list.map((Patient p) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: theme.colorScheme.primaryContainer,
                          foregroundColor: theme.colorScheme.primary,
                          child: Text(
                            p.fullName.isNotEmpty
                                ? p.fullName[0].toUpperCase()
                                : '?',
                          ),
                        ),
                        title: Text(
                          p.fullName,
                          style: theme.textTheme.bodyLarge,
                        ),
                        subtitle: Text(
                          p.patientNumber,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.go('/patients/${p.id}'),
                      );
                    }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSyncStatusCard(
    BuildContext context,
    AsyncValue<SyncSummary> syncAsync,
  ) {
    final ThemeData theme = Theme.of(context);
    final SyncSummary summary = syncAsync.valueOrNull ?? SyncSummary.empty;
    final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm');
    final String lastSyncText =
        summary.lastSyncedAt == null
            ? 'Not yet synchronized (local-only mode)'
            : fmt.format(summary.lastSyncedAt!.toLocal());

    return ClinicalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.sync_rounded, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Synchronization status',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const OfflineStatusBanner(),
            ],
          ),
          const SizedBox(height: 12),
          Text('Last sync: $lastSyncText', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              _MiniCountChip(
                label: 'Pending',
                value: summary.pendingCount,
                color:
                    summary.pendingCount > 0
                        ? AppColors.statusWarning
                        : theme.colorScheme.primary,
              ),
              const SizedBox(width: 10),
              _MiniCountChip(
                label: 'Failed',
                value: summary.failedCount,
                color:
                    summary.failedCount > 0
                        ? AppColors.statusDanger
                        : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              _MiniCountChip(
                label: 'Conflicts',
                value: summary.conflictCount,
                color:
                    summary.conflictCount > 0
                        ? AppColors.statusDanger
                        : theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _isSyncing ? null : _handleSync,
              icon: const Icon(Icons.sync_rounded, size: 18),
              label: Text(_isSyncing ? 'Checking...' : 'Check sync status'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivityCard(
    BuildContext context,
    AsyncValue<List<AuditLog>> activityAsync,
  ) {
    final ThemeData theme = Theme.of(context);
    final DateFormat fmt = DateFormat('d MMM, HH:mm');

    return ClinicalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Recent activities', style: theme.textTheme.titleMedium),
          const Divider(height: 16),
          activityAsync.when(
            loading:
                () => const ClinicalLoadingState(
                  label: 'Loading audit activity...',
                ),
            error:
                (Object err, _) => ClinicalErrorState(
                  title: 'Could not load activities',
                  message: '$err',
                ),
            data: (List<AuditLog> items) {
              if (items.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No clinical activity recorded yet. Every create, edit, '
                    'and status transition will appear here with timestamps.',
                  ),
                );
              }
              return Column(
                children:
                    items.map((AuditLog log) {
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.history_rounded,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        title: Text(
                          log.summary,
                          style: theme.textTheme.bodyMedium,
                        ),
                        subtitle: Text(
                          fmt.format(log.createdAt.toLocal()),
                          style: theme.textTheme.bodySmall,
                        ),
                      );
                    }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isPrimary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    if (isPrimary) {
      return FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label),
      );
    }
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}

class _MetricItem {
  const _MetricItem({
    required this.label,
    required this.value,
    required this.icon,
    this.accent,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color? accent;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.item});

  final _MetricItem item;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color iconColor = item.accent ?? theme.colorScheme.onSurfaceVariant;

    return ClinicalCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(item.icon, size: 18, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${item.value}',
            style: theme.textTheme.displaySmall?.copyWith(
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniCountChip extends StatelessWidget {
  const _MiniCountChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 2),
            Text(
              '$value',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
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
