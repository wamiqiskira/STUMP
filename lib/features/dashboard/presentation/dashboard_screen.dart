import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/clinical_constants.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_error_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../core/widgets/offline_status_banner.dart';
import '../../../core/widgets/sync_status_badge.dart';
import '../../../database/daos/cases_dao.dart';
import '../../../database/daos/dashboard_dao.dart';
import '../../../database/database_provider.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import 'dashboard_providers.dart';

final StreamProvider<List<CaseListItem>> _homeRecordsProvider =
    StreamProvider<List<CaseListItem>>((Ref ref) {
      return ref
          .watch(appDatabaseProvider)
          .casesDao
          .watchCases(sort: CaseSort.recentlyUpdated);
    });

/// Apple Notes–style Home Screen where every patient case record appears immediately
/// for instant 1-tap open, search, filter, and `+ New record` unified entry.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _filter =
      'all'; // all | prosthetics | orthotics | active | fabrication | fitting | completed
  bool _sortAlpha = false;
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
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  List<CaseListItem> _applyFilters(List<CaseListItem> all, String rawQuery) {
    final String q = rawQuery.trim().toLowerCase();
    return all.where((CaseListItem item) {
        final c = item.clinicalCase;
        final bool matchesFilter = switch (_filter) {
          'prosthetics' => c.domain == 'prosthetics',
          'orthotics' => c.domain == 'orthotics',
          'active' => !CaseStatus.completedValues.contains(c.status),
          'fabrication' => c.status == 'fabrication',
          'fitting' => CaseStatus.awaitingFittingValues.contains(c.status),
          'completed' => CaseStatus.completedValues.contains(c.status),
          _ => true,
        };
        if (!matchesFilter) return false;
        if (q.isEmpty) return true;
        return item.patient.fullName.toLowerCase().contains(q) ||
            item.patient.patientNumber.toLowerCase().contains(q) ||
            (item.patient.mobileNumber?.toLowerCase().contains(q) ?? false) ||
            c.jobNumber.toLowerCase().contains(q) ||
            item.displayDevice.toLowerCase().contains(q) ||
            (c.diagnosis?.toLowerCase().contains(q) ?? false);
      }).toList()
      ..sort((CaseListItem a, CaseListItem b) {
        if (_sortAlpha) {
          return a.patient.fullName.toLowerCase().compareTo(
            b.patient.fullName.toLowerCase(),
          );
        }
        return b.clinicalCase.updatedAt.compareTo(a.clinicalCase.updatedAt);
      });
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
    final AsyncValue<List<CaseListItem>> recordsAsync = ref.watch(
      _homeRecordsProvider,
    );
    final AsyncValue<SyncSummary> syncAsync = ref.watch(syncSummaryProvider);
    final String searchQuery = ref.watch(dashboardSearchQueryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(AppConstants.appName, style: theme.textTheme.titleLarge),
            Text('Patient records & notes', style: theme.textTheme.bodySmall),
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
              padding: const EdgeInsets.only(right: 10),
              child: FilledButton.icon(
                onPressed: () => context.go('/dashboard/records/new'),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New record'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: OutlinedButton.icon(
                onPressed: _isSyncing ? null : _handleSync,
                icon: Icon(
                  _isSyncing ? Icons.hourglass_top_rounded : Icons.sync_rounded,
                  size: 18,
                ),
                label: Text(_isSyncing ? 'Syncing...' : 'Sync now'),
              ),
            ),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/dashboard/records/new'),
        icon: const Icon(Icons.note_add_outlined),
        label: const Text('New record'),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 24 : 16,
            vertical: 14,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  // Instant search (Notes-style)
                  TextField(
                    controller: _searchController,
                    onChanged: (String value) {
                      ref
                          .read(dashboardSearchQueryProvider.notifier)
                          .setQuery(value);
                    },
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText:
                          'Search patient name, device, job no., or mobile',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon:
                          searchQuery.isEmpty
                              ? null
                              : IconButton(
                                tooltip: 'Clear search',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  ref
                                      .read(
                                        dashboardSearchQueryProvider.notifier,
                                      )
                                      .clear();
                                },
                              ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Quick 1-row filter chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        for (final (String id, String label)
                            in const <(String, String)>[
                              ('all', 'All records'),
                              ('prosthetics', 'Prosthetics'),
                              ('orthotics', 'Orthotics'),
                              ('active', 'Active'),
                              ('fabrication', 'In fabrication'),
                              ('fitting', 'Awaiting fitting'),
                              ('completed', 'Completed'),
                            ])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              label: Text(label),
                              selected: _filter == id,
                              onSelected: (_) => setState(() => _filter = id),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            avatar: Icon(
                              _sortAlpha
                                  ? Icons.sort_by_alpha_rounded
                                  : Icons.schedule_rounded,
                              size: 16,
                            ),
                            label: Text(_sortAlpha ? 'A-Z' : 'Recent'),
                            onPressed:
                                () => setState(() => _sortAlpha = !_sortAlpha),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Compact live counts strip (keeps pipeline stats visible without burying notes)
                  metricsAsync.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                    data:
                        (DashboardMetrics m) => SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: <Widget>[
                              _CompactStatPill(
                                'Patients',
                                m.totalPatients,
                                theme.colorScheme.primary,
                              ),
                              _CompactStatPill(
                                'Active',
                                m.activeCases,
                                AppColors.statusInfo,
                              ),
                              _CompactStatPill(
                                'Fabrication',
                                m.inFabrication,
                                AppColors.statusWarning,
                              ),
                              _CompactStatPill(
                                'Fitting',
                                m.awaitingFitting,
                                AppColors.statusInfo,
                              ),
                              _CompactStatPill(
                                'Done',
                                m.completedCases,
                                AppColors.statusSuccess,
                              ),
                              const SizedBox(width: 8),
                              TextButton.icon(
                                onPressed: () => context.go('/patients/new'),
                                icon: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  size: 16,
                                ),
                                label: const Text('Register patient'),
                              ),
                            ],
                          ),
                        ),
                  ),
                  const SizedBox(height: 14),

                  // NOTES-STYLE ALL PAST RECORDS FEED
                  recordsAsync.when(
                    loading:
                        () => const ClinicalCard(
                          child: ClinicalLoadingState(
                            label: 'Loading patient records...',
                          ),
                        ),
                    error:
                        (Object err, _) => ClinicalErrorState(
                          title: 'Could not load records',
                          message: '$err',
                        ),
                    data: (List<CaseListItem> allRecords) {
                      final List<CaseListItem> filtered = _applyFilters(
                        allRecords,
                        searchQuery,
                      );
                      if (filtered.isEmpty) {
                        return ClinicalCard(
                          child: ClinicalEmptyState(
                            icon: Icons.note_alt_outlined,
                            title:
                                allRecords.isEmpty
                                    ? 'No patient records yet'
                                    : 'No records match your filter',
                            message:
                                allRecords.isEmpty
                                    ? 'Start a single-page clinical record with patient info, '
                                        'Anatomical 1-inch circumferential & longitudinal diagrams, '
                                        'clinic sketchpad, notes, photos, and PDF export.'
                                    : 'Try clearing search text or switching the filter chip.',
                            actionLabel:
                                allRecords.isEmpty
                                    ? 'New record'
                                    : 'Clear filters',
                            onAction: () {
                              if (allRecords.isEmpty) {
                                context.go('/dashboard/records/new');
                              } else {
                                _searchController.clear();
                                ref
                                    .read(dashboardSearchQueryProvider.notifier)
                                    .clear();
                                setState(() => _filter = 'all');
                              }
                            },
                          ),
                        );
                      }

                      final int cols =
                          width >= 1100
                              ? 3
                              : width >= 700
                              ? 2
                              : 1;
                      final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm');

                      if (cols == 1) {
                        return Column(
                          children:
                              filtered
                                  .map(
                                    (CaseListItem item) => Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 10,
                                      ),
                                      child: _NoteRecordCard(
                                        item: item,
                                        updatedLabel: fmt.format(
                                          item.clinicalCase.updatedAt.toLocal(),
                                        ),
                                        onTap:
                                            () => context.go(
                                              '/dashboard/records/${item.clinicalCase.id}',
                                            ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                        );
                      }

                      return LayoutBuilder(
                        builder: (BuildContext context, BoxConstraints c) {
                          const double spacing = 12;
                          final double tileW =
                              (c.maxWidth - spacing * (cols - 1)) / cols;
                          return Wrap(
                            spacing: spacing,
                            runSpacing: spacing,
                            children:
                                filtered
                                    .map(
                                      (CaseListItem item) => SizedBox(
                                        width: tileW,
                                        child: _NoteRecordCard(
                                          item: item,
                                          updatedLabel: fmt.format(
                                            item.clinicalCase.updatedAt
                                                .toLocal(),
                                          ),
                                          onTap:
                                              () => context.go(
                                                '/dashboard/records/${item.clinicalCase.id}',
                                              ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                          );
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 18),

                  // Compact Sync Status footer bar (preserves Sync Center navigation)
                  _SyncFooterCard(
                    summary: syncAsync.valueOrNull ?? SyncSummary.empty,
                    isSyncing: _isSyncing,
                    onSync: _handleSync,
                    onOpenSyncCenter: () => context.go('/settings/sync'),
                  ),
                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteRecordCard extends StatelessWidget {
  const _NoteRecordCard({
    required this.item,
    required this.updatedLabel,
    required this.onTap,
  });

  final CaseListItem item;
  final String updatedLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final c = item.clinicalCase;
    final bool isProsthetic = c.domain == 'prosthetics';
    final CaseStatus st = CaseStatus.fromValue(c.status);
    final Color statusColor =
        CaseStatus.completedValues.contains(c.status)
            ? AppColors.statusSuccess
            : CaseStatus.awaitingFittingValues.contains(c.status)
            ? AppColors.statusInfo
            : c.status == 'fabrication'
            ? AppColors.statusWarning
            : theme.colorScheme.primary;

    return ClinicalCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.patient.fullName,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                c.laterality.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.displayDevice,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (c.diagnosis != null &&
              c.diagnosis!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              c.diagnosis!.trim(),
              style: theme.textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color:
                      isProsthetic
                          ? theme.colorScheme.primaryContainer
                          : AppColors.statusInfo.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  st.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${c.jobNumber} • $updatedLabel',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompactStatPill extends StatelessWidget {
  const _CompactStatPill(this.label, this.value, this.color);

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '$value',
            style: theme.textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
          const SizedBox(width: 5),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _SyncFooterCard extends StatelessWidget {
  const _SyncFooterCard({
    required this.summary,
    required this.isSyncing,
    required this.onSync,
    required this.onOpenSyncCenter,
  });

  final SyncSummary summary;
  final bool isSyncing;
  final VoidCallback onSync;
  final VoidCallback onOpenSyncCenter;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ClinicalCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.sync_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pending: ${summary.pendingCount} • Failed: ${summary.failedCount} • Conflicts: ${summary.conflictCount}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.end,
            children: <Widget>[
              TextButton(
                onPressed: isSyncing ? null : onSync,
                child: Text(isSyncing ? 'Checking...' : 'Check sync status'),
              ),
              TextButton(
                onPressed: onOpenSyncCenter,
                child: const Text('Open Sync Center'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
