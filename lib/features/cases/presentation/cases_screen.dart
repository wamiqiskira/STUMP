import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_error_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../core/widgets/offline_status_banner.dart';
import '../../../database/daos/cases_dao.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import 'case_providers.dart';

/// Offline-first clinical cases / jobs directory (Part 6).
class CasesScreen extends ConsumerStatefulWidget {
  const CasesScreen({super.key});

  @override
  ConsumerState<CasesScreen> createState() => _CasesScreenState();
}

class _CasesScreenState extends ConsumerState<CasesScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _searchController.clear();
    ref.read(caseSearchQueryProvider.notifier).clear();
    ref.read(caseDomainFilterProvider.notifier).setDomain(null);
    ref.read(caseStatusFilterProvider.notifier).setStatus(null);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool isWide = width >= 840;

    final String query = ref.watch(caseSearchQueryProvider);
    final String? domainFilter = ref.watch(caseDomainFilterProvider);
    final String? statusFilter = ref.watch(caseStatusFilterProvider);
    final CaseSort sort = ref.watch(caseSortProvider);
    final AsyncValue<List<CaseListItem>> listAsync = ref.watch(
      caseListProvider,
    );
    final int? count = listAsync.valueOrNull?.length;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: <Widget>[
            const Text('Cases'),
            if (count != null) ...<Widget>[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$count',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Device library',
            icon: const Icon(Icons.category_outlined),
            onPressed: () => context.go('/cases/devices'),
          ),
          if (width < 1024) ...<Widget>[
            const OfflineStatusBanner(),
            const SizedBox(width: 8),
          ],
          if (width >= 600)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: FilledButton.icon(
                onPressed: () => context.go('/cases/new'),
                icon: const Icon(Icons.add_box_outlined, size: 18),
                label: const Text('Create case'),
              ),
            ),
        ],
      ),
      floatingActionButton:
          width < 600
              ? FloatingActionButton.extended(
                onPressed: () => context.go('/cases/new'),
                icon: const Icon(Icons.add_box_outlined),
                label: const Text('New case'),
              )
              : null,
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            isWide ? 24 : 16,
            12,
            isWide ? 24 : 16,
            width < 600 ? 88 : 24,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(flex: 3, child: _buildSearchField(query)),
                        const SizedBox(width: 12),
                        SizedBox(width: 220, child: _buildSortDropdown(sort)),
                      ],
                    )
                  else ...<Widget>[
                    _buildSearchField(query),
                    const SizedBox(height: 10),
                    _buildSortDropdown(sort),
                  ],
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        _domainChip(domainFilter, null, 'All domains'),
                        const SizedBox(width: 8),
                        _domainChip(domainFilter, 'prosthetics', 'Prosthetics'),
                        const SizedBox(width: 8),
                        _domainChip(domainFilter, 'orthotics', 'Orthotics'),
                        const SizedBox(width: 16),
                        _statusChip(statusFilter, null, 'All statuses'),
                        ...<CaseStatus>[
                          CaseStatus.registered,
                          CaseStatus.assessment,
                          CaseStatus.measurementsPending,
                          CaseStatus.fabrication,
                          CaseStatus.trialFitting,
                          CaseStatus.delivered,
                        ].map(
                          (CaseStatus s) => Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: _statusChip(statusFilter, s.value, s.label),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  listAsync.when(
                    loading:
                        () => const ClinicalCard(
                          child: ClinicalLoadingState(
                            label: 'Loading cases from local SQLite...',
                          ),
                        ),
                    error:
                        (Object err, _) => ClinicalErrorState(
                          title: 'Could not load cases',
                          message: '$err',
                          onRetry: () => ref.invalidate(caseListProvider),
                        ),
                    data: (List<CaseListItem> items) {
                      if (items.isEmpty) {
                        final bool hasFilter =
                            query.trim().isNotEmpty ||
                            domainFilter != null ||
                            statusFilter != null;
                        return ClinicalCard(
                          child: ClinicalEmptyState(
                            icon:
                                hasFilter
                                    ? Icons.search_off_rounded
                                    : Icons.assignment_outlined,
                            title:
                                hasFilter
                                    ? 'No matching cases'
                                    : 'No clinical cases yet',
                            message:
                                hasFilter
                                    ? 'Try a different job number, patient name, '
                                        'diagnosis, or clear filters.'
                                    : 'Create a prosthetic or orthotic case '
                                        'linked to a patient offline. Job numbers '
                                        '(PO-YYYY-NNNNNN-NN) auto-increment.',
                            actionLabel:
                                hasFilter ? 'Clear filters' : 'Create case',
                            onAction:
                                hasFilter
                                    ? _clearFilters
                                    : () => context.go('/cases/new'),
                          ),
                        );
                      }

                      if (isWide) {
                        return LayoutBuilder(
                          builder: (
                            BuildContext context,
                            BoxConstraints constraints,
                          ) {
                            const double gap = 12;
                            final double tileWidth =
                                (constraints.maxWidth - gap) / 2;
                            return Wrap(
                              spacing: gap,
                              runSpacing: gap,
                              children:
                                  items.map((CaseListItem item) {
                                    return SizedBox(
                                      width: tileWidth,
                                      child: _CaseCard(
                                        item: item,
                                        onTap:
                                            () => context.go(
                                              '/cases/${item.clinicalCase.id}',
                                            ),
                                      ),
                                    );
                                  }).toList(),
                            );
                          },
                        );
                      }

                      return Column(
                        children:
                            items.map((CaseListItem item) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _CaseCard(
                                  item: item,
                                  onTap:
                                      () => context.go(
                                        '/cases/${item.clinicalCase.id}',
                                      ),
                                ),
                              );
                            }).toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField(String query) {
    return TextField(
      controller: _searchController,
      onChanged:
          (String v) => ref.read(caseSearchQueryProvider.notifier).setQuery(v),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search job number, patient, device, or diagnosis',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon:
            query.isEmpty
                ? null
                : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () {
                    _searchController.clear();
                    ref.read(caseSearchQueryProvider.notifier).clear();
                  },
                ),
      ),
    );
  }

  Widget _buildSortDropdown(CaseSort sort) {
    return DropdownButtonFormField<CaseSort>(
      isExpanded: true,
      initialValue: sort,
      decoration: const InputDecoration(
        labelText: 'Sort by',
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
      items:
          CaseSort.values
              .map(
                (CaseSort s) => DropdownMenuItem<CaseSort>(
                  value: s,
                  child: Text(s.label, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
      onChanged: (CaseSort? value) {
        if (value != null) {
          ref.read(caseSortProvider.notifier).setSort(value);
        }
      },
    );
  }

  Widget _domainChip(String? current, String? value, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: current == value,
      onSelected:
          (_) => ref.read(caseDomainFilterProvider.notifier).setDomain(value),
    );
  }

  Widget _statusChip(String? current, String? value, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: current == value,
      onSelected:
          (_) => ref.read(caseStatusFilterProvider.notifier).setStatus(value),
    );
  }
}

class _CaseCard extends StatelessWidget {
  const _CaseCard({required this.item, required this.onTap});

  final CaseListItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final c = item.clinicalCase;
    final CaseStatus status = CaseStatus.fromValue(c.status);
    final CasePriority priority = CasePriority.fromValue(c.priority);
    final Color statusColor =
        CaseStatus.completedValues.contains(c.status)
            ? AppColors.statusSuccess
            : c.status == CaseStatus.measurementsPending.value
            ? AppColors.statusWarning
            : theme.colorScheme.primary;

    return ClinicalCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  c.jobNumber,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  status.label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.patient.fullName,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            '${item.displayDevice}  •  ${AnatomicalRegion.fromValue(c.anatomicalRegion).label}  •  ${Laterality.values.firstWhere((l) => l.value == c.laterality, orElse: () => Laterality.notApplicable).label}',
            style: theme.textTheme.bodyMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (priority != CasePriority.routine) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: (priority == CasePriority.emergency
                        ? AppColors.statusDanger
                        : AppColors.statusWarning)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                priority.label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color:
                      priority == CasePriority.emergency
                          ? AppColors.statusDanger
                          : AppColors.statusWarning,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
