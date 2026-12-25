import 'dart:async' show unawaited;
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_error_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../database/daos/cases_dao.dart';
import '../../../database/database.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import '../../cases/presentation/case_providers.dart';
import '../domain/clinical_doc_models.dart';
import 'clinical_docs_providers.dart';

/// 4-tab clinical documentation workspace: History, Examination, Notes, Visits.
class ClinicalWorkspaceScreen extends ConsumerWidget {
  const ClinicalWorkspaceScreen({super.key, required this.caseId});

  final String caseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<CaseListItem?> caseAsync = ref.watch(
      caseByIdProvider(caseId),
    );

    return caseAsync.when(
      loading:
          () => Scaffold(
            appBar: AppBar(title: const Text('Clinical docs')),
            body: const ClinicalLoadingState(label: 'Loading case...'),
          ),
      error:
          (Object e, _) => Scaffold(
            appBar: AppBar(title: const Text('Clinical docs')),
            body: ClinicalErrorState(title: 'Case error', message: '$e'),
          ),
      data: (CaseListItem? caseItem) {
        if (caseItem == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Clinical docs')),
            body: const Center(child: Text('Case not found.')),
          );
        }
        final Case c = caseItem.clinicalCase;
        return DefaultTabController(
          length: 4,
          child: Scaffold(
            appBar: AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text('Clinical docs'),
                  Text(
                    '${c.jobNumber} • ${caseItem.patient.fullName}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                ],
              ),
              leading: IconButton(
                tooltip: 'Back to case',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go('/cases/${c.id}'),
              ),
              bottom: const TabBar(
                tabs: <Tab>[
                  Tab(text: 'History'),
                  Tab(text: 'Examination'),
                  Tab(text: 'Notes'),
                  Tab(text: 'Visits'),
                ],
              ),
            ),
            body: TabBarView(
              children: <Widget>[
                _HistoryTab(clinicalCase: c),
                _ExaminationTab(clinicalCase: c),
                _NotesTab(clinicalCase: c),
                _VisitsTab(clinicalCase: c),
              ],
            ),
          ),
        );
      },
    );
  }
}

Map<String, String> _decodeJsonMap(String raw) {
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is Map<String, Object?>) {
      return <String, String>{
        for (final MapEntry<String, Object?> e in decoded.entries)
          if (e.value != null) e.key: e.value.toString(),
      };
    }
  } catch (_) {
    // ignore
  }
  return const <String, String>{};
}

class _HistoryTab extends ConsumerStatefulWidget {
  const _HistoryTab({required this.clinicalCase});
  final Case clinicalCase;

  @override
  ConsumerState<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends ConsumerState<_HistoryTab> {
  final Map<String, TextEditingController> _ctrls =
      <String, TextEditingController>{};
  String? _editingId;
  bool _approved = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final ClinicalFieldSpec s
        in ClinicalDocSchemas.clinicalHistoryFields) {
      _ctrls[s.key] = TextEditingController();
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(clinicalDocsRepositoryProvider)
          .saveHistory(
            HistoryInput(
              caseId: widget.clinicalCase.id,
              patientId: widget.clinicalCase.patientId,
              existingHistoryId: _editingId,
              approved: _approved,
              fields: <String, String>{
                for (final MapEntry<String, TextEditingController> e
                    in _ctrls.entries)
                  e.key: e.value.text,
              },
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Clinical history saved offline')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _load(ClinicalHistory h) {
    final Map<String, String> values = _decodeJsonMap(h.structuredJson);
    setState(() {
      _editingId = h.id;
      _approved = h.approvedAt != null;
      for (final ClinicalFieldSpec s
          in ClinicalDocSchemas.clinicalHistoryFields) {
        _ctrls[s.key]!.text = values[s.key] ?? '';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm');
    final historiesAsync = ref.watch(
      caseHistoriesProvider(widget.clinicalCase.id),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClinicalCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _editingId == null
                          ? 'New structured clinical history'
                          : 'Edit clinical history',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    ...ClinicalDocSchemas.clinicalHistoryFields.map((spec) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TextFormField(
                          controller: _ctrls[spec.key],
                          maxLines: 2,
                          decoration: InputDecoration(labelText: spec.label),
                        ),
                      );
                    }),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _approved,
                      onChanged: (bool v) => setState(() => _approved = v),
                      title: const Text('Mark clinician reviewed'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        if (_editingId != null)
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _editingId = null;
                                _approved = false;
                                for (final c in _ctrls.values) {
                                  c.clear();
                                }
                              });
                            },
                            child: const Text('New entry'),
                          ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: _saving ? null : () => unawaited(_save()),
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: const Text('Save history'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              historiesAsync.when(
                loading: () => const ClinicalLoadingState(),
                error: (Object e, _) => Text('Error: $e'),
                data: (List<ClinicalHistory> list) {
                  if (list.isEmpty) {
                    return const Text('No saved history entries yet.');
                  }
                  return Column(
                    children:
                        list.map((ClinicalHistory h) {
                          final map = _decodeJsonMap(h.structuredJson);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ClinicalCard(
                              onTap: () => _load(h),
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  map['chief_complaint'] ??
                                      'Clinical history (${h.source})',
                                ),
                                subtitle: Text(
                                  'v${h.revision} • ${h.source} • ${fmt.format(h.createdAt.toLocal())}',
                                ),
                                trailing:
                                    h.approvedAt != null
                                        ? const Icon(
                                          Icons.verified_outlined,
                                          color: AppColors.statusSuccess,
                                        )
                                        : const Icon(Icons.edit_outlined),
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
    );
  }
}

class _ExaminationTab extends ConsumerStatefulWidget {
  const _ExaminationTab({required this.clinicalCase});
  final Case clinicalCase;

  @override
  ConsumerState<_ExaminationTab> createState() => _ExaminationTabState();
}

class _ExaminationTabState extends ConsumerState<_ExaminationTab> {
  late String _examType;
  String _status = 'draft';
  final Map<String, TextEditingController> _ctrls =
      <String, TextEditingController>{};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _examType =
        widget.clinicalCase.domain == 'prosthetics' ? 'prosthetic' : 'orthotic';
    _syncControllers();
  }

  void _syncControllers() {
    for (final ClinicalFieldSpec s in ClinicalDocSchemas.fieldsForAssessment(
      _examType,
    )) {
      _ctrls.putIfAbsent(s.key, TextEditingController.new);
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final List<ClinicalFieldSpec> specs =
          ClinicalDocSchemas.fieldsForAssessment(_examType);
      await ref
          .read(clinicalDocsRepositoryProvider)
          .saveAssessment(
            AssessmentInput(
              caseId: widget.clinicalCase.id,
              assessmentType: _examType,
              status: _status,
              findings: <String, String>{
                for (final ClinicalFieldSpec s in specs)
                  s.key: _ctrls[s.key]?.text ?? '',
              },
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved $_examType assessment offline')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<ClinicalFieldSpec> specs =
        ClinicalDocSchemas.fieldsForAssessment(_examType);
    final assessmentsAsync = ref.watch(
      caseAssessmentsProvider(widget.clinicalCase.id),
    );
    final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm');

    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SegmentedButton<String>(
                      segments: const <ButtonSegment<String>>[
                        ButtonSegment<String>(
                          value: 'general',
                          label: Text('General'),
                        ),
                        ButtonSegment<String>(
                          value: 'orthotic',
                          label: Text('Orthotic'),
                        ),
                        ButtonSegment<String>(
                          value: 'prosthetic',
                          label: Text('Prosthetic'),
                        ),
                      ],
                      selected: <String>{_examType},
                      onSelectionChanged: (Set<String> s) {
                        setState(() {
                          _examType = s.first;
                          _syncControllers();
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    ClinicalCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${_examType[0].toUpperCase()}${_examType.substring(1)} examination',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          ...specs.map((ClinicalFieldSpec spec) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: TextFormField(
                                controller: _ctrls[spec.key],
                                maxLines: 2,
                                decoration: InputDecoration(
                                  labelText: spec.label,
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    assessmentsAsync.when(
                      loading: () => const ClinicalLoadingState(),
                      error: (Object e, _) => Text('Error: $e'),
                      data: (List<ClinicalAssessment> list) {
                        if (list.isEmpty) return const SizedBox.shrink();
                        return Column(
                          children:
                              list.map((ClinicalAssessment a) {
                                final map = _decodeJsonMap(a.findingsJson);
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: ClinicalCard(
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        '${a.assessmentType.toUpperCase()} (${a.status})',
                                      ),
                                      subtitle: Text(
                                        '${map.length} recorded fields • v${a.revision} • ${fmt.format(a.updatedAt.toLocal())}',
                                      ),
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
        DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(color: Theme.of(context).colorScheme.outline),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: <Widget>[
                  ChoiceChip(
                    label: const Text('Draft'),
                    selected: _status == 'draft',
                    onSelected: (_) => setState(() => _status = 'draft'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Reviewed'),
                    selected: _status == 'reviewed',
                    onSelected: (_) => setState(() => _status = 'reviewed'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: _saving ? null : () => unawaited(_save()),
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: const Text('Save assessment'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NotesTab extends ConsumerWidget {
  const _NotesTab({required this.clinicalCase});
  final Case clinicalCase;

  Future<void> _showNoteDialog(
    BuildContext context,
    WidgetRef ref, {
    ClinicalNote? existing,
  }) async {
    final ({String body, String noteType})? result =
        await showDialog<({String body, String noteType})>(
          context: context,
          builder: (_) => _NoteDialog(existing: existing),
        );
    if (result != null && result.body.isNotEmpty) {
      await ref
          .read(clinicalDocsRepositoryProvider)
          .saveNote(
            ClinicalNoteInput(
              caseId: clinicalCase.id,
              body: result.body,
              noteType: result.noteType,
              existingNoteId: existing?.id,
            ),
          );
    }
  }

  Future<void> _showNoteHistory(BuildContext context, String noteId) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext ctx) {
        return Consumer(
          builder: (BuildContext context, WidgetRef ref, _) {
            final revAsync = ref.watch(noteRevisionsProvider(noteId));
            final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm:ss');
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Note revision history',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    revAsync.when(
                      loading: () => const ClinicalLoadingState(),
                      error: (Object e, _) => Text('Error: $e'),
                      data: (List<AuditLog> logs) {
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children:
                              logs.map((AuditLog l) {
                                final diff =
                                    l.diffJson != null
                                        ? _decodeJsonMap(l.diffJson!)
                                        : const <String, String>{};
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(l.summary),
                                  subtitle: Text(
                                    '${diff['new_body'] ?? ''}\n${fmt.format(l.createdAt.toLocal())}',
                                  ),
                                );
                              }).toList(),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm');
    final notesAsync = ref.watch(caseNotesProvider(clinicalCase.id));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              FilledButton.icon(
                onPressed: () => unawaited(_showNoteDialog(context, ref)),
                icon: const Icon(Icons.note_add_outlined, size: 18),
                label: const Text('Add note'),
              ),
              const SizedBox(height: 12),
              notesAsync.when(
                loading: () => const ClinicalLoadingState(),
                error: (Object e, _) => Text('Error: $e'),
                data: (List<ClinicalNote> list) {
                  if (list.isEmpty) {
                    return const ClinicalCard(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('No clinical notes recorded yet.'),
                      ),
                    );
                  }
                  return Column(
                    children:
                        list.map((ClinicalNote n) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ClinicalCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Chip(
                                        label: Text(
                                          n.noteType.replaceAll('_', ' '),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'v${n.revision} • ${fmt.format(n.updatedAt.toLocal())}',
                                        style:
                                            Theme.of(
                                              context,
                                            ).textTheme.bodySmall,
                                      ),
                                      const Spacer(),
                                      IconButton(
                                        tooltip: 'Note history',
                                        icon: const Icon(
                                          Icons.history_rounded,
                                          size: 18,
                                        ),
                                        onPressed:
                                            () => unawaited(
                                              _showNoteHistory(context, n.id),
                                            ),
                                      ),
                                      IconButton(
                                        tooltip: 'Edit note',
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                        ),
                                        onPressed:
                                            () => unawaited(
                                              _showNoteDialog(
                                                context,
                                                ref,
                                                existing: n,
                                              ),
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(n.body),
                                ],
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
    );
  }
}

class _VisitsTab extends ConsumerWidget {
  const _VisitsTab({required this.clinicalCase});
  final Case clinicalCase;

  Future<void> _showVisitDialog(BuildContext context, WidgetRef ref) async {
    final ({String visitType, String summary})? result =
        await showDialog<({String visitType, String summary})>(
          context: context,
          builder: (_) => const _VisitDialog(),
        );
    if (result != null) {
      await ref
          .read(clinicalDocsRepositoryProvider)
          .createVisit(
            VisitInput(
              caseId: clinicalCase.id,
              patientId: clinicalCase.patientId,
              visitType: result.visitType,
              summary: result.summary,
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm');
    final visitsAsync = ref.watch(caseVisitsProvider(clinicalCase.id));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              FilledButton.icon(
                onPressed: () => unawaited(_showVisitDialog(context, ref)),
                icon: const Icon(Icons.event_note_outlined, size: 18),
                label: const Text('Log visit'),
              ),
              const SizedBox(height: 12),
              visitsAsync.when(
                loading: () => const ClinicalLoadingState(),
                error: (Object e, _) => Text('Error: $e'),
                data: (List<Visit> list) {
                  if (list.isEmpty) {
                    return const ClinicalCard(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('No clinical visits logged yet.'),
                      ),
                    );
                  }
                  return Column(
                    children:
                        list.map((Visit v) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ClinicalCard(
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.event_note_outlined),
                                title: Text(v.visitType),
                                subtitle: Text(
                                  '${v.summary ?? 'No summary'}\n${fmt.format(v.visitDate.toLocal())}',
                                ),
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
    );
  }
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({this.existing});
  final ClinicalNote? existing;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final TextEditingController _bodyCtrl;
  late String _noteType;

  @override
  void initState() {
    super.initState();
    _bodyCtrl = TextEditingController(text: widget.existing?.body ?? '');
    _noteType = widget.existing?.noteType ?? 'general';
  }

  @override
  void dispose() {
    _bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add clinical note' : 'Edit note'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _noteType,
              decoration: const InputDecoration(labelText: 'Note type'),
              items:
                  ClinicalDocSchemas.noteTypes
                      .map(
                        (String t) => DropdownMenuItem<String>(
                          value: t,
                          child: Text(t.replaceAll('_', ' ')),
                        ),
                      )
                      .toList(),
              onChanged: (String? v) {
                if (v != null) setState(() => _noteType = v);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _bodyCtrl,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Clinical note'),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed:
              () => Navigator.of(
                context,
              ).pop((body: _bodyCtrl.text.trim(), noteType: _noteType)),
          child: const Text('Save note'),
        ),
      ],
    );
  }
}

class _VisitDialog extends StatefulWidget {
  const _VisitDialog();

  @override
  State<_VisitDialog> createState() => _VisitDialogState();
}

class _VisitDialogState extends State<_VisitDialog> {
  final TextEditingController _summaryCtrl = TextEditingController();
  String _visitType = ClinicalDocSchemas.visitTypes.first;

  @override
  void dispose() {
    _summaryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Log clinical visit'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _visitType,
            decoration: const InputDecoration(labelText: 'Visit type'),
            items:
                ClinicalDocSchemas.visitTypes
                    .map(
                      (String t) =>
                          DropdownMenuItem<String>(value: t, child: Text(t)),
                    )
                    .toList(),
            onChanged: (String? v) {
              if (v != null) setState(() => _visitType = v);
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _summaryCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Visit summary'),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed:
              () => Navigator.of(
                context,
              ).pop((visitType: _visitType, summary: _summaryCtrl.text.trim())),
          child: const Text('Save visit'),
        ),
      ],
    );
  }
}
