import 'dart:async' show unawaited;
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_error_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../database/daos/cases_dao.dart';
import '../../../database/database.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import 'case_providers.dart';

/// Clinical case detail view featuring design attributes & 12-stage status history.
class CaseDetailScreen extends ConsumerWidget {
  const CaseDetailScreen({super.key, required this.caseId});

  final String caseId;

  Future<void> _showStatusDialog(
    BuildContext context,
    WidgetRef ref,
    Case clinicalCase,
  ) async {
    CaseStatus selected = CaseStatus.fromValue(clinicalCase.status);
    final TextEditingController notesCtrl = TextEditingController();

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setLocalState) {
            return AlertDialog(
              title: const Text('Update case status'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    DropdownButtonFormField<CaseStatus>(
                      isExpanded: true,
                      initialValue: selected,
                      decoration: const InputDecoration(
                        labelText: 'New status',
                      ),
                      items:
                          CaseStatus.values
                              .map(
                                (CaseStatus s) => DropdownMenuItem<CaseStatus>(
                                  value: s,
                                  child: Text(s.label),
                                ),
                              )
                              .toList(),
                      onChanged: (CaseStatus? v) {
                        if (v != null) {
                          setLocalState(() => selected = v);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Transition notes (optional)',
                        hintText: 'Reason or clinical note',
                      ),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Save status'),
                ),
              ],
            );
          },
        );
      },
    );

    final String noteText = notesCtrl.text;
    notesCtrl.dispose();

    if (confirmed != true || !context.mounted) return;
    await ref
        .read(caseRepositoryProvider)
        .transitionCaseStatus(
          caseId: clinicalCase.id,
          newStatus: selected,
          notes: noteText,
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status updated to ${selected.label}')),
      );
    }
  }

  Map<String, String> _decodeDesign(String rawJson) {
    try {
      final Object? decoded = jsonDecode(rawJson);
      if (decoded is Map<String, Object?>) {
        return <String, String>{
          for (final MapEntry<String, Object?> e in decoded.entries)
            if (e.value != null && e.value.toString().trim().isNotEmpty)
              e.key: e.value.toString(),
        };
      }
    } catch (_) {
      // ignore invalid json
    }
    return const <String, String>{};
  }

  String _humanizeKey(String key) {
    final String spaced = key.replaceAll('_', ' ');
    if (spaced.isEmpty) return key;
    return '${spaced[0].toUpperCase()}${spaced.substring(1)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final bool isWide = MediaQuery.sizeOf(context).width >= 840;
    final DateFormat tsFmt = DateFormat('d MMM yyyy, HH:mm:ss');

    final AsyncValue<CaseListItem?> itemAsync = ref.watch(
      caseByIdProvider(caseId),
    );
    final AsyncValue<List<AuditLog>> historyAsync = ref.watch(
      caseHistoryProvider(caseId),
    );

    return itemAsync.when(
      loading:
          () => Scaffold(
            appBar: AppBar(title: const Text('Case details')),
            body: const ClinicalLoadingState(label: 'Loading case...'),
          ),
      error:
          (Object err, _) => Scaffold(
            appBar: AppBar(title: const Text('Case details')),
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ClinicalErrorState(
                title: 'Could not load case',
                message: '$err',
              ),
            ),
          ),
      data: (CaseListItem? item) {
        if (item == null) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Case details'),
              leading: IconButton(
                tooltip: 'Back to cases',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go('/cases'),
              ),
            ),
            body: Center(
              child: ClinicalEmptyState(
                icon: Icons.assignment_late_outlined,
                title: 'Case not found',
                message: 'This case may have been archived or removed.',
                actionLabel: 'Back to cases',
                onAction: () => context.go('/cases'),
              ),
            ),
          );
        }

        final Case c = item.clinicalCase;
        final CaseStatus currentStatus = CaseStatus.fromValue(c.status);
        final int currentIndex = CaseStatus.values.indexOf(currentStatus);
        final Map<String, String> design = _decodeDesign(c.designJson);

        final Widget specCard = ClinicalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Clinical & design specification',
                style: theme.textTheme.titleMedium,
              ),
              const Divider(height: 20),
              _DetailRow(
                'Domain',
                c.domain == 'prosthetics' ? 'Prosthetics' : 'Orthotics',
              ),
              _DetailRow(
                'Region',
                AnatomicalRegion.fromValue(c.anatomicalRegion).label,
              ),
              _DetailRow('Device snapshot', item.displayDevice),
              _DetailRow(
                'Laterality',
                Laterality.values
                    .firstWhere(
                      (l) => l.value == c.laterality,
                      orElse: () => Laterality.notApplicable,
                    )
                    .label,
              ),
              _DetailRow('Priority', CasePriority.fromValue(c.priority).label),
              _DetailRow('Diagnosis', c.diagnosis ?? 'Not recorded'),
              _DetailRow('Referral info', c.referralInfo ?? 'Not recorded'),
              _DetailRow('Clinician', item.clinicianName ?? 'Unassigned'),
              _DetailRow('Notes', c.notes ?? 'None'),
              _DetailRow('Revision', 'v${c.revision}', tabular: true),
              if (design.isNotEmpty) ...<Widget>[
                const Divider(height: 24),
                Text('Design attributes', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                ...design.entries.map(
                  (MapEntry<String, String> e) =>
                      _DetailRow(_humanizeKey(e.key), e.value),
                ),
              ],
            ],
          ),
        );

        final Widget workflowCard = ClinicalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '12-stage lifecycle progress',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children:
                    CaseStatus.values.asMap().entries.map((entry) {
                      final int idx = entry.key;
                      final CaseStatus st = entry.value;
                      final bool isCurrent = idx == currentIndex;
                      final bool isPast = idx < currentIndex;
                      final Color color =
                          isCurrent
                              ? theme.colorScheme.primary
                              : isPast
                              ? AppColors.statusSuccess
                              : theme.colorScheme.onSurfaceVariant;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color:
                              isCurrent
                                  ? theme.colorScheme.primaryContainer
                                  : isPast
                                  ? AppColors.statusSuccess.withValues(
                                    alpha: 0.1,
                                  )
                                  : theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color:
                                isCurrent
                                    ? theme.colorScheme.primary
                                    : Colors.transparent,
                          ),
                        ),
                        child: Text(
                          st.label,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: color,
                            fontWeight:
                                isCurrent ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      );
                    }).toList(),
              ),
            ],
          ),
        );

        final Widget historyCard = ClinicalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Status & audit history (append-only)',
                style: theme.textTheme.titleMedium,
              ),
              const Divider(height: 20),
              historyAsync.when(
                loading:
                    () =>
                        const ClinicalLoadingState(label: 'Loading history...'),
                error:
                    (Object err, _) => ClinicalErrorState(
                      title: 'History error',
                      message: '$err',
                    ),
                data: (List<AuditLog> logs) {
                  if (logs.isEmpty) {
                    return const Text('No history entries recorded.');
                  }
                  return Column(
                    children:
                        logs.map((AuditLog log) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Icon(
                                  log.action == 'status_change'
                                      ? Icons.swap_horiz_rounded
                                      : log.action == 'create'
                                      ? Icons.add_circle_outline_rounded
                                      : Icons.edit_outlined,
                                  size: 18,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        log.summary,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color:
                                                  theme.colorScheme.onSurface,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${log.action.toUpperCase()}  •  ${tsFmt.format(log.createdAt.toLocal())}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              fontFeatures:
                                                  AppTypography.tabularFigures,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                  );
                },
              ),
            ],
          ),
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(
              c.jobNumber,
              style: theme.textTheme.titleLarge?.copyWith(
                fontFeatures: AppTypography.tabularFigures,
              ),
            ),
            leading: IconButton(
              tooltip: 'Back to cases',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => context.go('/cases'),
            ),
            actions: <Widget>[
              IconButton(
                tooltip: 'Edit case',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => context.go('/cases/${c.id}/edit'),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.icon(
                  onPressed:
                      () => unawaited(_showStatusDialog(context, ref, c)),
                  icon: const Icon(Icons.update_rounded, size: 18),
                  label: const Text('Update status'),
                ),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isWide ? 24 : 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      ClinicalCard(
                        onTap: () => context.go('/patients/${item.patient.id}'),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: <Widget>[
                            CircleAvatar(
                              backgroundColor:
                                  theme.colorScheme.primaryContainer,
                              foregroundColor: theme.colorScheme.primary,
                              child: const Icon(Icons.person_outline_rounded),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    item.patient.fullName,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    item.patient.patientNumber,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontFeatures:
                                          AppTypography.tabularFigures,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Chip(label: Text(currentStatus.label)),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: <Widget>[
                          FilledButton.icon(
                            onPressed:
                                () => context.go('/dashboard/records/${c.id}'),
                            icon: const Icon(
                              Icons.assignment_outlined,
                              size: 18,
                            ),
                            label: const Text('Unified diagram sheet'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed:
                                () => context.go('/cases/${c.id}/measurements'),
                            icon: const Icon(
                              Icons.straighten_rounded,
                              size: 18,
                            ),
                            label: const Text('Measurements'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed:
                                () => context.go('/cases/${c.id}/clinical'),
                            icon: const Icon(
                              Icons.fact_check_outlined,
                              size: 18,
                            ),
                            label: const Text('Clinical docs'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed:
                                () => context.go('/cases/${c.id}/photos'),
                            icon: const Icon(
                              Icons.photo_camera_outlined,
                              size: 18,
                            ),
                            label: const Text('Photos'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed:
                                () => context.go('/cases/${c.id}/anatomy'),
                            icon: const Icon(
                              Icons.accessibility_new_rounded,
                              size: 18,
                            ),
                            label: const Text('3D Anatomy'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed:
                                () => context.go('/cases/${c.id}/ai-interview'),
                            icon: const Icon(Icons.mic_none_rounded, size: 18),
                            label: const Text('AI Interview'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed:
                                () => context.go('/cases/${c.id}/fabrication'),
                            icon: const Icon(Icons.build_outlined, size: 18),
                            label: const Text('Fabrication & fitting'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed:
                                () => context.go('/cases/${c.id}/reports'),
                            icon: const Icon(
                              Icons.picture_as_pdf_outlined,
                              size: 18,
                            ),
                            label: const Text('Reports / PDF'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (isWide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(child: specCard),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                children: <Widget>[
                                  workflowCard,
                                  const SizedBox(height: 16),
                                  historyCard,
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...<Widget>[
                        workflowCard,
                        const SizedBox(height: 16),
                        specCard,
                        const SizedBox(height: 16),
                        historyCard,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value, {this.tabular = false});

  final String label;
  final String value;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 2,
            child: Text(label, style: theme.textTheme.bodyMedium),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
                fontFeatures: tabular ? AppTypography.tabularFigures : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
