import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_error_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../core/widgets/offline_status_banner.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import '../../measurements/domain/measurement_models.dart';
import '../../measurements/presentation/measurement_providers.dart';

/// Versioned measurement template library (Part 9).
class TemplatesScreen extends ConsumerStatefulWidget {
  const TemplatesScreen({super.key});

  @override
  ConsumerState<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends ConsumerState<TemplatesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool isWide = width >= 840;

    final String query = ref.watch(templateSearchQueryProvider);
    final String? domain = ref.watch(templateDomainFilterProvider);
    final String? status = ref.watch(templateStatusFilterProvider);
    final AsyncValue<List<TemplateWithFields>> listAsync = ref.watch(
      templateListProvider,
    );
    final int? count = listAsync.valueOrNull?.length;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: <Widget>[
            const Text('Templates'),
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
                onPressed: () => context.go('/templates/new'),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New template'),
              ),
            ),
        ],
      ),
      floatingActionButton:
          width < 600
              ? FloatingActionButton.extended(
                onPressed: () => context.go('/templates/new'),
                icon: const Icon(Icons.add_rounded),
                label: const Text('New template'),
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
                  ClinicalCard(
                    borderColor: AppColors.statusWarning.withValues(alpha: 0.4),
                    backgroundColor: AppColors.statusWarning.withValues(
                      alpha: 0.06,
                    ),
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(
                          Icons.verified_user_outlined,
                          color: AppColors.statusWarning,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Starter measurement protocols are labelled DRAFT '
                            'example structures until reviewed by a qualified '
                            'Prosthetics & Orthotics professional.',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _searchCtrl,
                    onChanged:
                        (String v) => ref
                            .read(templateSearchQueryProvider.notifier)
                            .setQuery(v),
                    decoration: InputDecoration(
                      hintText: 'Search templates by name, domain, or region',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon:
                          query.isEmpty
                              ? null
                              : IconButton(
                                tooltip: 'Clear search',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  ref
                                      .read(
                                        templateSearchQueryProvider.notifier,
                                      )
                                      .clear();
                                },
                              ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        ChoiceChip(
                          label: const Text('All domains'),
                          selected: domain == null,
                          onSelected:
                              (_) => ref
                                  .read(templateDomainFilterProvider.notifier)
                                  .setDomain(null),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Prosthetics'),
                          selected: domain == 'prosthetics',
                          onSelected:
                              (_) => ref
                                  .read(templateDomainFilterProvider.notifier)
                                  .setDomain('prosthetics'),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Orthotics'),
                          selected: domain == 'orthotics',
                          onSelected:
                              (_) => ref
                                  .read(templateDomainFilterProvider.notifier)
                                  .setDomain('orthotics'),
                        ),
                        const SizedBox(width: 14),
                        ChoiceChip(
                          label: const Text('All statuses'),
                          selected: status == null,
                          onSelected:
                              (_) => ref
                                  .read(templateStatusFilterProvider.notifier)
                                  .setStatus(null),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('DRAFT'),
                          selected: status == 'draft',
                          onSelected:
                              (_) => ref
                                  .read(templateStatusFilterProvider.notifier)
                                  .setStatus('draft'),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Archived'),
                          selected: status == 'archived',
                          onSelected:
                              (_) => ref
                                  .read(templateStatusFilterProvider.notifier)
                                  .setStatus('archived'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  listAsync.when(
                    loading:
                        () => const ClinicalCard(
                          child: ClinicalLoadingState(
                            label: 'Loading templates from SQLite...',
                          ),
                        ),
                    error:
                        (Object err, _) => ClinicalErrorState(
                          title: 'Could not load templates',
                          message: '$err',
                        ),
                    data: (List<TemplateWithFields> items) {
                      if (items.isEmpty) {
                        return const ClinicalCard(
                          child: ClinicalEmptyState(
                            icon: Icons.straighten_outlined,
                            title: 'No matching templates',
                            message:
                                'Adjust your search/filters or create a new '
                                'versioned DRAFT measurement template.',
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
                                  items.map((TemplateWithFields item) {
                                    return SizedBox(
                                      width: tileWidth,
                                      child: _TemplateCard(
                                        item: item,
                                        onTap:
                                            () => context.go(
                                              '/templates/${item.template.id}',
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
                            items.map((TemplateWithFields item) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _TemplateCard(
                                  item: item,
                                  onTap:
                                      () => context.go(
                                        '/templates/${item.template.id}',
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
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.item, required this.onTap});

  final TemplateWithFields item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final tpl = item.template;
    final TemplateReviewStatus review = TemplateReviewStatus.fromValue(
      tpl.reviewStatus,
    );
    final Color badgeColor = switch (review) {
      TemplateReviewStatus.clinicallyReviewed => AppColors.statusSuccess,
      TemplateReviewStatus.inReview => AppColors.statusInfo,
      TemplateReviewStatus.archived => theme.colorScheme.onSurfaceVariant,
      TemplateReviewStatus.draft => AppColors.statusWarning,
    };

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
                  tpl.name,
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  review.label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: badgeColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${tpl.domain == 'prosthetics' ? 'Prosthetics' : 'Orthotics'} • '
            '${AnatomicalRegion.fromValue(tpl.anatomicalRegion).label} • '
            '${item.fields.length} measurements',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'v${item.version.versionNumber} (${item.version.versionLabel}) • ${tpl.license}',
            style: theme.textTheme.bodySmall?.copyWith(
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}
