import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_error_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../core/widgets/offline_status_banner.dart';
import '../../../database/daos/patients_dao.dart';
import '../../../shared/themes/app_typography.dart';
import 'patient_providers.dart';
import 'widgets/patient_list_card.dart';

/// Offline-first patient directory with search, filter chips, and sorting.
class PatientsScreen extends ConsumerStatefulWidget {
  const PatientsScreen({super.key});

  @override
  ConsumerState<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends ConsumerState<PatientsScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _searchController.clear();
    ref.read(patientSearchQueryProvider.notifier).clear();
    ref.read(patientFilterProvider.notifier).setFilter(PatientFilter.all);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool isWide = width >= 840;

    final String query = ref.watch(patientSearchQueryProvider);
    final PatientFilter filter = ref.watch(patientFilterProvider);
    final PatientSort sort = ref.watch(patientSortProvider);
    final AsyncValue<List<PatientListItem>> listAsync = ref.watch(
      patientListProvider,
    );
    final int? count = listAsync.valueOrNull?.length;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: <Widget>[
            const Text('Patients'),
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
          if (width < 1024) ...<Widget>[
            const OfflineStatusBanner(),
            const SizedBox(width: 8),
          ],
          if (width >= 600)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: FilledButton.icon(
                onPressed: () => context.go('/patients/new'),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text('Register patient'),
              ),
            ),
        ],
      ),
      floatingActionButton:
          width < 600
              ? FloatingActionButton.extended(
                onPressed: () => context.go('/patients/new'),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Register'),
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
                  _buildSearchAndSortRow(query, sort, isWide),
                  const SizedBox(height: 12),
                  _buildFilterChips(filter),
                  const SizedBox(height: 16),
                  listAsync.when(
                    loading:
                        () => const ClinicalCard(
                          child: ClinicalLoadingState(
                            label: 'Loading patients from local SQLite...',
                          ),
                        ),
                    error:
                        (Object err, _) => ClinicalErrorState(
                          title: 'Could not load patients',
                          message: '$err',
                          onRetry: () => ref.invalidate(patientListProvider),
                        ),
                    data: (List<PatientListItem> items) {
                      if (items.isEmpty) {
                        final bool hasFilterOrQuery =
                            query.trim().isNotEmpty ||
                            filter != PatientFilter.all;
                        return ClinicalCard(
                          child: ClinicalEmptyState(
                            icon:
                                hasFilterOrQuery
                                    ? Icons.search_off_rounded
                                    : Icons.people_outline_rounded,
                            title:
                                hasFilterOrQuery
                                    ? 'No matching patients'
                                    : 'No patients registered yet',
                            message:
                                hasFilterOrQuery
                                    ? 'Try a different name, patient ID, phone, '
                                        'job number, or clear your filters.'
                                    : 'Register a patient completely offline. '
                                        'A unique PO-YYYY-NNNNNN ID, consents, '
                                        'and audit log are saved automatically.',
                            actionLabel:
                                hasFilterOrQuery
                                    ? 'Clear filters'
                                    : 'Register first patient',
                            onAction:
                                hasFilterOrQuery
                                    ? _clearFilters
                                    : () => context.go('/patients/new'),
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
                                  items.map((PatientListItem item) {
                                    return SizedBox(
                                      width: tileWidth,
                                      child: PatientListCard(
                                        item: item,
                                        onTap:
                                            () => context.go(
                                              '/patients/${item.patient.id}',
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
                            items.map((PatientListItem item) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: PatientListCard(
                                  item: item,
                                  onTap:
                                      () => context.go(
                                        '/patients/${item.patient.id}',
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

  Widget _buildSearchAndSortRow(String query, PatientSort sort, bool isWide) {
    final Widget searchField = TextField(
      controller: _searchController,
      onChanged: (String value) {
        ref.read(patientSearchQueryProvider.notifier).setQuery(value);
      },
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search by name, ID, phone, or job number',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon:
            query.isEmpty
                ? null
                : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () {
                    _searchController.clear();
                    ref.read(patientSearchQueryProvider.notifier).clear();
                  },
                ),
      ),
    );

    final Widget sortControl = DropdownButtonFormField<PatientSort>(
      initialValue: sort,
      decoration: const InputDecoration(
        labelText: 'Sort by',
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
      items:
          PatientSort.values
              .map(
                (PatientSort s) => DropdownMenuItem<PatientSort>(
                  value: s,
                  child: Text(s.label, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
      onChanged: (PatientSort? value) {
        if (value != null) {
          ref.read(patientSortProvider.notifier).setSort(value);
        }
      },
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(flex: 3, child: searchField),
          const SizedBox(width: 12),
          SizedBox(width: 220, child: sortControl),
        ],
      );
    }

    return Column(
      children: <Widget>[searchField, const SizedBox(height: 10), sortControl],
    );
  }

  Widget _buildFilterChips(PatientFilter selected) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children:
            PatientFilter.values.map((PatientFilter f) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(f.label),
                  selected: selected == f,
                  onSelected: (_) {
                    ref.read(patientFilterProvider.notifier).setFilter(f);
                  },
                ),
              );
            }).toList(),
      ),
    );
  }
}
