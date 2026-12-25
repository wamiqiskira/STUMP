import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/utilities/age_calculator.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_error_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../core/widgets/offline_status_banner.dart';
import '../../../database/database.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import 'patient_providers.dart';
import 'widgets/patient_consent_badges.dart';

/// Multi-tab clinical Patient Profile covering all 9 Part 5.3 sections.
class PatientProfileScreen extends ConsumerStatefulWidget {
  const PatientProfileScreen({super.key, required this.patientId});

  final String patientId;

  @override
  ConsumerState<PatientProfileScreen> createState() =>
      _PatientProfileScreenState();
}

class _PatientProfileScreenState extends ConsumerState<PatientProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ref.read(patientRepositoryProvider).touchLastAccessed(widget.patientId),
      );
    });
  }

  Future<void> _confirmArchive(Patient patient) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Archive patient?'),
          content: Text(
            'Archive ${patient.fullName} (${patient.patientNumber})? '
            'The record is soft-deleted from the active list while keeping '
            'its audit log and preventing reuse of this patient number.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.statusDanger,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Archive'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;
    await ref
        .read(patientRepositoryProvider)
        .archivePatient(patientId: patient.id, reason: 'Archived from profile');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Archived ${patient.patientNumber}')),
      );
      context.go('/patients');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool isWide = width >= 840;

    final AsyncValue<Patient?> patientAsync = ref.watch(
      patientByIdProvider(widget.patientId),
    );
    final AsyncValue<List<PatientConsent>> consentsAsync = ref.watch(
      patientConsentsProvider(widget.patientId),
    );

    return patientAsync.when(
      loading:
          () => Scaffold(
            appBar: AppBar(title: const Text('Patient profile')),
            body: const ClinicalLoadingState(label: 'Loading patient...'),
          ),
      error:
          (Object err, _) => Scaffold(
            appBar: AppBar(title: const Text('Patient profile')),
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ClinicalErrorState(
                title: 'Could not load patient',
                message: '$err',
                onRetry:
                    () => ref.invalidate(patientByIdProvider(widget.patientId)),
              ),
            ),
          ),
      data: (Patient? patient) {
        if (patient == null) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Patient profile'),
              leading: IconButton(
                tooltip: 'Back to patients',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go('/patients'),
              ),
            ),
            body: Center(
              child: ClinicalEmptyState(
                icon: Icons.person_off_outlined,
                title: 'Patient not found',
                message: 'This patient may have been archived or removed.',
                actionLabel: 'Back to patients',
                onAction: () => context.go('/patients'),
              ),
            ),
          );
        }

        final List<PatientConsent> consents =
            consentsAsync.valueOrNull ?? const <PatientConsent>[];

        return DefaultTabController(
          length: 9,
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                patient.fullName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              leading: IconButton(
                tooltip: 'Back to patients',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go('/patients'),
              ),
              actions: <Widget>[
                if (width < 1024 && width >= 600)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: OfflineStatusBanner(),
                  ),
                IconButton(
                  tooltip: 'Edit patient',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => context.go('/patients/${patient.id}/edit'),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More actions',
                  onSelected: (String value) {
                    if (value == 'archive') {
                      unawaited(_confirmArchive(patient));
                    }
                  },
                  itemBuilder:
                      (BuildContext context) => const <PopupMenuEntry<String>>[
                        PopupMenuItem<String>(
                          value: 'archive',
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.archive_outlined,
                                size: 18,
                                color: AppColors.statusDanger,
                              ),
                              SizedBox(width: 8),
                              Text('Archive patient'),
                            ],
                          ),
                        ),
                      ],
                ),
              ],
              bottom: const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: <Tab>[
                  Tab(text: 'Overview'),
                  Tab(text: 'Clinical Cases'),
                  Tab(text: 'Measurements'),
                  Tab(text: 'Clinical History'),
                  Tab(text: 'Photographs'),
                  Tab(text: 'Documents'),
                  Tab(text: 'Fabrication'),
                  Tab(text: 'Follow-up'),
                  Tab(text: 'Activity Log'),
                ],
              ),
            ),
            body: Column(
              children: <Widget>[
                Container(
                  width: double.infinity,
                  color: theme.colorScheme.surface,
                  padding: EdgeInsets.symmetric(
                    horizontal: isWide ? 24 : 16,
                    vertical: 12,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: _PatientHeaderBanner(
                        patient: patient,
                        consents: consents,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: TabBarView(
                    children: <Widget>[
                      _OverviewTab(
                        patient: patient,
                        consents: consents,
                        isWide: isWide,
                      ),
                      _CasesTab(patientId: patient.id),
                      _MeasurementsTab(patientId: patient.id),
                      _HistoryTab(patientId: patient.id),
                      _PhotographsTab(patientId: patient.id),
                      _DocumentsTab(patientId: patient.id),
                      _FabricationTab(patientId: patient.id),
                      _FollowUpTab(patientId: patient.id),
                      _ActivityLogTab(patientId: patient.id),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PatientHeaderBanner extends StatelessWidget {
  const _PatientHeaderBanner({required this.patient, required this.consents});

  final Patient patient;
  final List<PatientConsent> consents;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? ageLabel = AgeCalculator.calculate(patient.dateOfBirth);
    final String? sexLabel = PatientSex.fromValue(patient.sex)?.label;
    final bool hasAllergies =
        patient.allergies != null && patient.allergies!.trim().isNotEmpty;

    final List<String> details = <String>[
      if (ageLabel != null) ageLabel,
      if (sexLabel != null && sexLabel != 'Prefer not to state') sexLabel,
      if (patient.mobileNumber != null &&
          patient.mobileNumber!.trim().isNotEmpty)
        patient.mobileNumber!.trim(),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                patient.patientNumber,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ),
            if (details.isNotEmpty)
              Text(details.join('  •  '), style: theme.textTheme.bodyMedium),
            PatientConsentBadges(consents: consents),
          ],
        ),
        if (hasAllergies) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.statusDanger.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.statusDanger.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 16,
                  color: AppColors.statusDanger,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Allergies / sensitivities: ${patient.allergies!.trim()}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.statusDanger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    required this.patient,
    required this.consents,
    required this.isWide,
  });

  final Patient patient;
  final List<PatientConsent> consents;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final DateFormat dateFmt = DateFormat('d MMM yyyy');
    final DateFormat tsFmt = DateFormat('d MMM yyyy, HH:mm');
    final String? ageLabel = AgeCalculator.calculate(patient.dateOfBirth);
    final double? bmi = AgeCalculator.calculateBmi(
      heightCm: patient.heightCm,
      weightKg: patient.weightKg,
    );

    final Widget demographicsCard = _InfoCard(
      title: 'Identification & contact',
      rows: <_InfoPair>[
        _InfoPair('Patient ID', patient.patientNumber, tabular: true),
        _InfoPair(
          'Date of birth',
          patient.dateOfBirth == null
              ? 'Not recorded'
              : '${dateFmt.format(patient.dateOfBirth!.toLocal())}${ageLabel != null ? ' ($ageLabel)' : ''}',
        ),
        _InfoPair(
          'Sex',
          PatientSex.fromValue(patient.sex)?.label ?? 'Not specified',
        ),
        _InfoPair('Mobile', patient.mobileNumber ?? 'Not recorded'),
        _InfoPair('Alt. phone', patient.altPhone ?? 'Not recorded'),
        _InfoPair('Email', patient.email ?? 'Not recorded'),
        _InfoPair(
          'Emergency contact',
          patient.emergencyContact ?? 'Not recorded',
        ),
        _InfoPair('Address', patient.address ?? 'Not recorded'),
      ],
    );

    final Widget clinicalCard = _InfoCard(
      title: 'Clinical baseline',
      rows: <_InfoPair>[
        _InfoPair(
          'Height',
          patient.heightCm != null ? '${patient.heightCm} cm' : 'Not recorded',
          tabular: true,
        ),
        _InfoPair(
          'Weight',
          patient.weightKg != null ? '${patient.weightKg} kg' : 'Not recorded',
          tabular: true,
        ),
        if (bmi != null)
          _InfoPair('BMI', bmi.toStringAsFixed(1), tabular: true),
        _InfoPair(
          'Dominant hand',
          DominantHand.fromValue(patient.dominantHand)?.label ??
              'Not specified',
        ),
        _InfoPair('Occupation', patient.occupation ?? 'Not recorded'),
        _InfoPair('Allergies', patient.allergies ?? 'None recorded'),
        _InfoPair('Medical history', patient.medicalHistory ?? 'Not recorded'),
        _InfoPair(
          'Surgical history',
          patient.surgicalHistory ?? 'Not recorded',
        ),
        _InfoPair(
          'Existing devices',
          patient.existingDevices ?? 'None recorded',
        ),
      ],
    );

    final Widget adminCard = _InfoCard(
      title: 'Administrative & consents',
      rows: <_InfoPair>[
        _InfoPair(
          'Registration date',
          dateFmt.format(patient.registrationDate.toLocal()),
        ),
        _InfoPair(
          'Referring clinician',
          patient.referringClinician ?? 'Not recorded',
        ),
        _InfoPair(
          'Referral hospital',
          patient.referralHospital ?? 'Not recorded',
        ),
        _InfoPair('Record revision', 'v${patient.revision}', tabular: true),
        _InfoPair('Sync state', patient.syncState),
        ...ConsentType.values.map((ConsentType type) {
          PatientConsent? match;
          for (final PatientConsent c in consents) {
            if (c.consentType == type.value) {
              match = c;
              break;
            }
          }
          final bool active =
              match != null && match.granted && match.revokedAt == null;
          final String value =
              active && match.grantedAt != null
                  ? 'Granted (${tsFmt.format(match.grantedAt!.toLocal())})'
                  : active
                  ? 'Granted'
                  : 'Not granted';
          return _InfoPair(type.label, value);
        }),
      ],
    );

    return SingleChildScrollView(
      padding: EdgeInsets.all(isWide ? 24 : 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child:
              isWide
                  ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          children: <Widget>[
                            demographicsCard,
                            const SizedBox(height: 16),
                            adminCard,
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: clinicalCard),
                    ],
                  )
                  : Column(
                    children: <Widget>[
                      demographicsCard,
                      const SizedBox(height: 16),
                      clinicalCard,
                      const SizedBox(height: 16),
                      adminCard,
                    ],
                  ),
        ),
      ),
    );
  }
}

class _InfoPair {
  const _InfoPair(this.label, this.value, {this.tabular = false});
  final String label;
  final String value;
  final bool tabular;
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.rows});

  final String title;
  final List<_InfoPair> rows;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ClinicalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: theme.textTheme.titleMedium),
          const Divider(height: 20),
          ...rows.map((_InfoPair row) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    flex: 2,
                    child: Text(row.label, style: theme.textTheme.bodyMedium),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Text(
                      row.value,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                        fontFeatures:
                            row.tabular ? AppTypography.tabularFigures : null,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _CasesTab extends ConsumerWidget {
  const _CasesTab({required this.patientId});
  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final casesAsync = ref.watch(patientCasesProvider(patientId));
    return _TabScrollBody(
      child: casesAsync.when(
        loading: () => const ClinicalLoadingState(label: 'Loading cases...'),
        error:
            (Object e, _) =>
                ClinicalErrorState(title: 'Cases error', message: '$e'),
        data: (List<Case> list) {
          if (list.isEmpty) {
            return ClinicalCard(
              child: ClinicalEmptyState(
                icon: Icons.assignment_outlined,
                title: 'No clinical cases yet',
                message:
                    'Create unlimited prosthetic and orthotic cases '
                    '(PO-YYYY-NNNNNN-NN) linked to this patient.',
                actionLabel: 'Create case',
                onAction: () => context.go('/cases/new?patientId=$patientId'),
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              FilledButton.icon(
                onPressed: () => context.go('/cases/new?patientId=$patientId'),
                icon: const Icon(Icons.add_box_outlined, size: 18),
                label: const Text('New case'),
              ),
              const SizedBox(height: 12),
              ...list.map((Case c) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ClinicalCard(
                    onTap: () => context.go('/cases/${c.id}'),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.assignment_outlined),
                      title: Text(
                        c.jobNumber,
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(
                          fontFeatures: AppTypography.tabularFigures,
                        ),
                      ),
                      subtitle: Text(
                        '${c.deviceNameSnapshot ?? c.domain} • ${AnatomicalRegion.fromValue(c.anatomicalRegion).label} • ${c.laterality}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          IconButton(
                            tooltip: 'Open unified sheet',
                            icon: const Icon(
                              Icons.assignment_ind_outlined,
                              size: 20,
                            ),
                            onPressed:
                                () => context.go('/dashboard/records/${c.id}'),
                          ),
                          Chip(
                            label: Text(CaseStatus.fromValue(c.status).label),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class _MeasurementsTab extends ConsumerWidget {
  const _MeasurementsTab({required this.patientId});
  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncVal = ref.watch(patientMeasurementsProvider(patientId));
    return _TabScrollBody(
      child: asyncVal.when(
        loading:
            () => const ClinicalLoadingState(label: 'Loading measurements...'),
        error:
            (Object e, _) =>
                ClinicalErrorState(title: 'Measurements error', message: '$e'),
        data: (List<Measurement> list) {
          if (list.isEmpty) {
            return const ClinicalCard(
              child: ClinicalEmptyState(
                icon: Icons.straighten_outlined,
                badgeText: 'Phase 4 module',
                title: 'No measurements recorded',
                message:
                    'Template-driven measurements with bilateral comparison and '
                    'revision history arrive in Phase 4.',
              ),
            );
          }
          return Column(
            children:
                list.map((Measurement m) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ClinicalCard(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(m.measurementName),
                        subtitle: Text(m.laterality),
                        trailing: Text(
                          m.numericValue != null
                              ? '${m.numericValue} ${m.displayUnit}'
                              : (m.textValue ?? '—'),
                        ),
                      ),
                    ),
                  );
                }).toList(),
          );
        },
      ),
    );
  }
}

class _HistoryTab extends ConsumerWidget {
  const _HistoryTab({required this.patientId});
  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncVal = ref.watch(patientHistoriesProvider(patientId));
    return _TabScrollBody(
      child: asyncVal.when(
        loading:
            () => const ClinicalLoadingState(
              label: 'Loading clinical history...',
            ),
        error:
            (Object e, _) =>
                ClinicalErrorState(title: 'History error', message: '$e'),
        data: (List<ClinicalHistory> list) {
          if (list.isEmpty) {
            return const ClinicalCard(
              child: ClinicalEmptyState(
                icon: Icons.description_outlined,
                badgeText: 'Phase 5 & Phase 10',
                title: 'No clinical history entries',
                message:
                    'Structured manual history forms arrive in Phase 5, and '
                    'secure AI voice interviews arrive in Phase 10.',
              ),
            );
          }
          return Column(
            children:
                list
                    .map(
                      (ClinicalHistory h) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ClinicalCard(
                          child: Text('History entry (${h.source})'),
                        ),
                      ),
                    )
                    .toList(),
          );
        },
      ),
    );
  }
}

class _PhotographsTab extends ConsumerWidget {
  const _PhotographsTab({required this.patientId});
  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncVal = ref.watch(patientPhotographsProvider(patientId));
    return _TabScrollBody(
      child: asyncVal.when(
        loading:
            () => const ClinicalLoadingState(label: 'Loading photographs...'),
        error:
            (Object e, _) =>
                ClinicalErrorState(title: 'Photographs error', message: '$e'),
        data: (List<Photograph> list) {
          if (list.isEmpty) {
            return const ClinicalCard(
              child: ClinicalEmptyState(
                icon: Icons.photo_camera_outlined,
                title: 'No clinical photographs yet',
                message:
                    'Open a clinical case to capture categorized photographs '
                    'with editable vector annotation layers.',
              ),
            );
          }
          return Column(
            children:
                list
                    .map(
                      (Photograph ph) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ClinicalCard(child: Text(ph.category)),
                      ),
                    )
                    .toList(),
          );
        },
      ),
    );
  }
}

class _DocumentsTab extends ConsumerWidget {
  const _DocumentsTab({required this.patientId});
  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncVal = ref.watch(patientDocumentsProvider(patientId));
    return _TabScrollBody(
      child: asyncVal.when(
        loading:
            () => const ClinicalLoadingState(label: 'Loading documents...'),
        error:
            (Object e, _) =>
                ClinicalErrorState(title: 'Documents error', message: '$e'),
        data: (List<Document> list) {
          if (list.isEmpty) {
            return const ClinicalCard(
              child: ClinicalEmptyState(
                icon: Icons.picture_as_pdf_outlined,
                title: 'No generated documents yet',
                message:
                    'Open a clinical case to generate offline printable PDF '
                    'reports, measurement sheets, and delivery records.',
              ),
            );
          }
          return Column(
            children:
                list
                    .map(
                      (Document d) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ClinicalCard(child: Text(d.title)),
                      ),
                    )
                    .toList(),
          );
        },
      ),
    );
  }
}

class _FabricationTab extends StatelessWidget {
  const _FabricationTab({required this.patientId});
  final String patientId;

  @override
  Widget build(BuildContext context) {
    return const _TabScrollBody(
      child: ClinicalCard(
        child: ClinicalEmptyState(
          icon: Icons.build_outlined,
          title: 'Fabrication lifecycle',
          message:
              'Open any clinical case and tap "Fabrication & fitting" to manage '
              'casting, STL/OBJ scans, design revisions, fabrication, and trials.',
        ),
      ),
    );
  }
}

class _FollowUpTab extends ConsumerWidget {
  const _FollowUpTab({required this.patientId});
  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncVal = ref.watch(patientFollowUpsProvider(patientId));
    return _TabScrollBody(
      child: asyncVal.when(
        loading:
            () => const ClinicalLoadingState(label: 'Loading follow-ups...'),
        error:
            (Object e, _) =>
                ClinicalErrorState(title: 'Follow-ups error', message: '$e'),
        data: (List<FollowUp> list) {
          if (list.isEmpty) {
            return const ClinicalCard(
              child: ClinicalEmptyState(
                icon: Icons.event_repeat_outlined,
                title: 'No follow-ups scheduled',
                message:
                    'Post-delivery reviews and scheduled outcome follow-ups '
                    'created inside a case appear here automatically.',
              ),
            );
          }
          return Column(
            children:
                list
                    .map(
                      (FollowUp f) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ClinicalCard(
                          child: Text('${f.status}: ${f.observations ?? ''}'),
                        ),
                      ),
                    )
                    .toList(),
          );
        },
      ),
    );
  }
}

class _ActivityLogTab extends ConsumerWidget {
  const _ActivityLogTab({required this.patientId});
  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm:ss');
    final asyncVal = ref.watch(patientAuditLogsProvider(patientId));

    return _TabScrollBody(
      child: asyncVal.when(
        loading:
            () => const ClinicalLoadingState(label: 'Loading activity log...'),
        error:
            (Object e, _) =>
                ClinicalErrorState(title: 'Activity log error', message: '$e'),
        data: (List<AuditLog> items) {
          if (items.isEmpty) {
            return const ClinicalCard(
              child: ClinicalEmptyState(
                icon: Icons.history_rounded,
                title: 'No audit activity yet',
                message:
                    'Creates, edits, and status updates are recorded here.',
              ),
            );
          }
          return Column(
            children:
                items.map((AuditLog log) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ClinicalCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            log.action == 'create'
                                ? Icons.add_circle_outline_rounded
                                : log.action == 'archive'
                                ? Icons.archive_outlined
                                : Icons.edit_outlined,
                            size: 18,
                            color:
                                log.action == 'archive'
                                    ? AppColors.statusDanger
                                    : Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  log.summary,
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${log.action.toUpperCase()}  •  ${fmt.format(log.createdAt.toLocal())}',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.bodySmall?.copyWith(
                                    fontFeatures: AppTypography.tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
          );
        },
      ),
    );
  }
}

class _TabScrollBody extends StatelessWidget {
  const _TabScrollBody({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool isWide = MediaQuery.sizeOf(context).width >= 840;
    return SingleChildScrollView(
      padding: EdgeInsets.all(isWide ? 24 : 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: child,
        ),
      ),
    );
  }
}
