import 'dart:async' show unawaited;
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/utilities/unit_converter.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_error_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../database/daos/cases_dao.dart';
import '../../../database/database.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import '../../cases/presentation/case_providers.dart';
import '../domain/measurement_models.dart';
import 'measurement_providers.dart';

/// Guided 3-step universal measurement session (Part 8.3).
///
/// Step 0: Session setup (template + explicit Right/Left side for bilateral).
/// Step 1: Guided one-field-at-a-time input with lossless unit conversion.
/// Step 2: Summary, bilateral comparison table, and revision history.
class MeasurementSessionScreen extends ConsumerStatefulWidget {
  const MeasurementSessionScreen({super.key, required this.caseId});

  final String caseId;

  @override
  ConsumerState<MeasurementSessionScreen> createState() =>
      _MeasurementSessionScreenState();
}

class _MeasurementSessionScreenState
    extends ConsumerState<MeasurementSessionScreen> {
  int _step = 0; // 0 = setup, 1 = entry, 2 = summary
  int _fieldIndex = 0;
  String? _selectedTemplateId;
  String _activeSide = 'right';
  String _displayUnit = 'cm';

  final TextEditingController _valueCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _reasonCtrl = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _valueCtrl.dispose();
    _notesCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  void _initSideFromCase(Case c) {
    if (_step != 0) return;
    if (c.laterality == 'left') {
      _activeSide = 'left';
    } else if (c.laterality == 'midline' || c.laterality == 'not_applicable') {
      _activeSide = c.laterality;
    }
  }

  TemplateWithFields? _pickDefaultTemplate(
    List<TemplateWithFields> templates,
    Case c,
  ) {
    if (_selectedTemplateId != null) {
      for (final TemplateWithFields t in templates) {
        if (t.template.id == _selectedTemplateId) return t;
      }
    }
    if (c.deviceId != null) {
      for (final TemplateWithFields t in templates) {
        if (t.template.deviceId == c.deviceId) return t;
      }
    }
    for (final TemplateWithFields t in templates) {
      if (t.template.domain == c.domain &&
          t.template.anatomicalRegion == c.anatomicalRegion) {
        return t;
      }
    }
    return templates.isEmpty ? null : templates.first;
  }

  Measurement? _findExisting(
    List<Measurement> recorded,
    String name,
    String side,
  ) {
    for (final Measurement m in recorded) {
      if (m.measurementName == name && m.laterality == side) return m;
    }
    return null;
  }

  void _loadFieldIntoInputs(
    TemplateMeasurement field,
    List<Measurement> recorded,
  ) {
    final Measurement? existing = _findExisting(
      recorded,
      field.label,
      _activeSide,
    );
    final List<String> allowed = UnitConverter.allowedUnitsFor(
      field.canonicalUnit,
    );
    _displayUnit =
        existing != null && allowed.contains(existing.displayUnit)
            ? existing.displayUnit
            : allowed.first;

    if (existing != null) {
      if (field.canonicalUnit == 'text') {
        _valueCtrl.text = existing.textValue ?? '';
      } else if (existing.numericValue != null) {
        final double converted = UnitConverter.convert(
          value: existing.numericValue!,
          fromUnit: existing.canonicalUnit,
          toUnit: _displayUnit,
        );
        _valueCtrl.text = UnitConverter.formatValue(converted);
      } else {
        _valueCtrl.text = '';
      }
      _notesCtrl.text = existing.notes ?? '';
    } else {
      _valueCtrl.clear();
      _notesCtrl.clear();
    }
    _reasonCtrl.clear();
  }

  double? _softBound(String rulesJson, String key) {
    try {
      final Object? decoded = jsonDecode(rulesJson);
      if (decoded is Map<String, Object?> && decoded[key] is num) {
        return (decoded[key]! as num).toDouble();
      }
    } catch (_) {
      // ignore
    }
    return null;
  }

  Future<void> _saveCurrentFieldAndAdvance({
    required Case c,
    required TemplateWithFields tpl,
    required TemplateMeasurement field,
    required List<Measurement> recorded,
  }) async {
    if (_isSaving) return;
    final bool isText = field.canonicalUnit == 'text';
    final String raw = _valueCtrl.text.trim();
    final Measurement? existing = _findExisting(
      recorded,
      field.label,
      _activeSide,
    );

    if (raw.isEmpty) {
      if (field.isRequired) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a value or tap Skip.')),
        );
        return;
      }
      _advance(tpl, recorded);
      return;
    }

    double? numVal;
    if (!isText) {
      numVal = double.tryParse(raw);
      if (numVal == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid numerical value.')),
        );
        return;
      }
    }

    setState(() => _isSaving = true);
    try {
      await ref
          .read(measurementRepositoryProvider)
          .saveMeasurement(
            MeasurementEntryInput(
              caseId: c.id,
              patientId: c.patientId,
              templateId: tpl.template.id,
              templateVersionId: tpl.version.id,
              measurementName: field.label,
              measurementType: field.measurementType,
              numericValueDisplay: isText ? null : numVal,
              textValue: isText ? raw : null,
              canonicalUnit: field.canonicalUnit,
              displayUnit: isText ? 'text' : _displayUnit,
              laterality: _activeSide,
              anatomicalRegion: tpl.template.anatomicalRegion,
              anatomicalLandmark: field.landmarkCode,
              patientPosition: field.patientPosition,
              measurementTechnique: field.measurementMethod,
              notes: _notesCtrl.text,
              correctionReason: _reasonCtrl.text,
              existingMeasurementId: existing?.id,
            ),
          );
      if (mounted) {
        _advance(tpl, recorded);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _advance(TemplateWithFields tpl, List<Measurement> recorded) {
    if (_fieldIndex + 1 < tpl.fields.length) {
      setState(() {
        _fieldIndex++;
        _loadFieldIntoInputs(tpl.fields[_fieldIndex], recorded);
      });
    } else {
      setState(() => _step = 2);
    }
  }

  Future<void> _showHistorySheet(Measurement m) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext ctx) {
        return Consumer(
          builder: (BuildContext context, WidgetRef ref, _) {
            final revAsync = ref.watch(measurementRevisionsProvider(m.id));
            final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm:ss');
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Revision history — ${m.measurementName}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    revAsync.when(
                      loading: () => const ClinicalLoadingState(),
                      error:
                          (Object e, _) => Text('Could not load history: $e'),
                      data: (List<MeasurementRevision> revs) {
                        if (revs.isEmpty) {
                          return const Text(
                            'Original value has not been modified.',
                          );
                        }
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children:
                              revs.map((MeasurementRevision r) {
                                final String prev =
                                    r.previousNumericValue != null
                                        ? '${UnitConverter.formatValue(r.previousNumericValue!)} ${r.unit}'
                                        : (r.previousTextValue ?? '—');
                                final String next =
                                    r.newNumericValue != null
                                        ? '${UnitConverter.formatValue(r.newNumericValue!)} ${r.unit}'
                                        : (r.newTextValue ?? '—');
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.history_rounded),
                                  title: Text('$prev  →  $next'),
                                  subtitle: Text(
                                    '${r.reason ?? 'Clinician update'} • ${fmt.format(r.changedAt.toLocal())}',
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
  Widget build(BuildContext context) {
    final AsyncValue<CaseListItem?> caseAsync = ref.watch(
      caseByIdProvider(widget.caseId),
    );
    final AsyncValue<List<TemplateWithFields>> tplAsync = ref.watch(
      templateListProvider,
    );
    final AsyncValue<List<Measurement>> measAsync = ref.watch(
      caseMeasurementsProvider(widget.caseId),
    );

    return caseAsync.when(
      loading:
          () => Scaffold(
            appBar: AppBar(title: const Text('Measurements')),
            body: const ClinicalLoadingState(label: 'Loading case...'),
          ),
      error:
          (Object e, _) => Scaffold(
            appBar: AppBar(title: const Text('Measurements')),
            body: ClinicalErrorState(title: 'Case error', message: '$e'),
          ),
      data: (CaseListItem? caseItem) {
        if (caseItem == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Measurements')),
            body: const Center(child: Text('Case not found.')),
          );
        }

        final Case c = caseItem.clinicalCase;
        _initSideFromCase(c);

        final List<TemplateWithFields> templates =
            (tplAsync.valueOrNull ?? const <TemplateWithFields>[])
                .where((t) => t.template.reviewStatus != 'archived')
                .toList();
        final List<Measurement> recorded =
            measAsync.valueOrNull ?? const <Measurement>[];
        final TemplateWithFields? selectedTpl = _pickDefaultTemplate(
          templates,
          c,
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(
              _step == 0
                  ? 'Measurement setup'
                  : _step == 1
                  ? 'Guided measurement (${_activeSide.toUpperCase()})'
                  : 'Measurement summary',
            ),
            leading: IconButton(
              tooltip: 'Back to case',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => context.go('/cases/${c.id}'),
            ),
            actions: <Widget>[
              TextButton.icon(
                onPressed: () => context.go('/dashboard/records/${c.id}'),
                icon: const Icon(Icons.draw_outlined, size: 16),
                label: const Text('Diagram sheet'),
              ),
              if (_step == 1)
                TextButton(
                  onPressed: () => setState(() => _step = 2),
                  child: const Text('Summary'),
                ),
            ],
          ),
          body: SafeArea(
            top: false,
            child:
                selectedTpl == null
                    ? const ClinicalLoadingState(
                      label: 'Loading measurement templates...',
                    )
                    : _step == 0
                    ? _buildSetupStep(context, caseItem, templates, selectedTpl)
                    : _step == 1
                    ? _buildEntryStep(context, c, selectedTpl, recorded)
                    : _buildSummaryStep(context, c, selectedTpl, recorded),
          ),
        );
      },
    );
  }

  Widget _buildSetupStep(
    BuildContext context,
    CaseListItem caseItem,
    List<TemplateWithFields> templates,
    TemplateWithFields selectedTpl,
  ) {
    final ThemeData theme = Theme.of(context);
    final Case c = caseItem.clinicalCase;
    final bool isBilateral = c.laterality == 'bilateral';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClinicalCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      caseItem.patient.fullName,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${c.jobNumber} • ${caseItem.displayDevice} • ${c.laterality}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ClinicalCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Select measurement template',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: selectedTpl.template.id,
                      decoration: const InputDecoration(
                        labelText: 'Protocol template',
                      ),
                      items:
                          templates
                              .map(
                                (t) => DropdownMenuItem<String>(
                                  value: t.template.id,
                                  child: Text(t.template.name),
                                ),
                              )
                              .toList(),
                      onChanged: (String? v) {
                        if (v != null) {
                          setState(() => _selectedTemplateId = v);
                        }
                      },
                    ),
                    if (selectedTpl.template.reviewStatus ==
                        'draft') ...<Widget>[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.statusWarning.withValues(
                            alpha: 0.08,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'DRAFT template — configurable example structure pending qualified P&O review.',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (isBilateral) ...<Widget>[
                const SizedBox(height: 16),
                ClinicalCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Select side to measure (never auto-copied)',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<String>(
                        segments: const <ButtonSegment<String>>[
                          ButtonSegment<String>(
                            value: 'right',
                            label: Text('Right session'),
                          ),
                          ButtonSegment<String>(
                            value: 'left',
                            label: Text('Left session'),
                          ),
                        ],
                        selected: <String>{_activeSide},
                        onSelectionChanged: (Set<String> s) {
                          setState(() => _activeSide = s.first);
                        },
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    final recorded =
                        ref.read(caseMeasurementsProvider(c.id)).valueOrNull ??
                        const <Measurement>[];
                    setState(() {
                      _selectedTemplateId = selectedTpl.template.id;
                      _fieldIndex = 0;
                      _step = 1;
                      if (selectedTpl.fields.isNotEmpty) {
                        _loadFieldIntoInputs(
                          selectedTpl.fields.first,
                          recorded,
                        );
                      }
                    });
                  },
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Start guided measurements'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEntryStep(
    BuildContext context,
    Case c,
    TemplateWithFields tpl,
    List<Measurement> recorded,
  ) {
    final ThemeData theme = Theme.of(context);
    final TemplateMeasurement field = tpl.fields[_fieldIndex];
    final bool isText = field.canonicalUnit == 'text';
    final List<String> allowedUnits = UnitConverter.allowedUnitsFor(
      field.canonicalUnit,
    );
    final Measurement? existing = _findExisting(
      recorded,
      field.label,
      _activeSide,
    );

    final double? parsed =
        isText ? null : double.tryParse(_valueCtrl.text.trim());
    final double? canonicalPreview =
        parsed == null
            ? null
            : UnitConverter.convert(
              value: parsed,
              fromUnit: _displayUnit,
              toUnit: field.canonicalUnit,
            );
    final double? softMin = _softBound(field.validationRulesJson, 'soft_min');
    final double? softMax = _softBound(field.validationRulesJson, 'soft_max');
    final bool outOfSoftRange =
        canonicalPreview != null &&
        ((softMin != null && canonicalPreview < softMin) ||
            (softMax != null && canonicalPreview > softMax));

    return Column(
      children: <Widget>[
        LinearProgressIndicator(value: (_fieldIndex + 1) / tpl.fields.length),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Field ${_fieldIndex + 1} of ${tpl.fields.length}${field.isRequired ? ' • Required' : ' • Optional'}',
                      style: theme.textTheme.labelMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(field.label, style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 12),
                    ClinicalCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: <Widget>[
                              Chip(
                                label: Text(
                                  MeasurementMethod.fromValue(
                                    field.measurementMethod,
                                  ).label,
                                ),
                              ),
                              if (field.landmarkCode != null)
                                ActionChip(
                                  avatar: const Icon(
                                    Icons.accessibility_new_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'View ${field.landmarkCode} in 3D',
                                  ),
                                  onPressed:
                                      () => context.go(
                                        '/cases/${c.id}/anatomy?landmark=${Uri.encodeComponent(field.landmarkCode!)}&model=${Uri.encodeComponent(tpl.template.anatomicalRegion == 'upper_limb'
                                            ? 'upper_limb'
                                            : tpl.template.anatomicalRegion == 'spine_trunk'
                                            ? 'spine'
                                            : 'lower_limb')}',
                                      ),
                                ),
                              if (field.patientPosition != null)
                                Chip(label: Text(field.patientPosition!)),
                            ],
                          ),
                          if (field.instructions != null) ...<Widget>[
                            const SizedBox(height: 8),
                            Text(
                              field.instructions!,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ClinicalCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          if (!isText && allowedUnits.length > 1) ...<Widget>[
                            Wrap(
                              spacing: 8,
                              children:
                                  allowedUnits.map((String unit) {
                                    return ChoiceChip(
                                      label: Text(unit),
                                      selected: _displayUnit == unit,
                                      onSelected: (_) {
                                        final double? cur = double.tryParse(
                                          _valueCtrl.text.trim(),
                                        );
                                        setState(() {
                                          if (cur != null) {
                                            final double nextVal =
                                                UnitConverter.convert(
                                                  value: cur,
                                                  fromUnit: _displayUnit,
                                                  toUnit: unit,
                                                );
                                            _valueCtrl.text =
                                                UnitConverter.formatValue(
                                                  nextVal,
                                                );
                                          }
                                          _displayUnit = unit;
                                        });
                                      },
                                    );
                                  }).toList(),
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: _valueCtrl,
                            onChanged: (_) => setState(() {}),
                            keyboardType:
                                isText
                                    ? TextInputType.multiline
                                    : const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                            maxLines: isText ? 3 : 1,
                            style:
                                isText
                                    ? theme.textTheme.bodyLarge
                                    : theme.textTheme.displaySmall?.copyWith(
                                      fontFeatures:
                                          AppTypography.tabularFigures,
                                    ),
                            decoration: InputDecoration(
                              labelText: isText ? 'Observation' : 'Value',
                              suffixText: isText ? null : _displayUnit,
                            ),
                          ),
                          if (canonicalPreview != null &&
                              _displayUnit != field.canonicalUnit) ...<Widget>[
                            const SizedBox(height: 8),
                            Text(
                              'Stored canonically: ${UnitConverter.formatValue(canonicalPreview)} ${field.canonicalUnit}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontFeatures: AppTypography.tabularFigures,
                              ),
                            ),
                          ],
                          if (outOfSoftRange) ...<Widget>[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.statusWarning.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Outside typical example range ($softMin–$softMax ${field.canonicalUnit}). Verify entry.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppColors.statusWarning,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _notesCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Notes (optional)',
                            ),
                          ),
                          if (existing != null) ...<Widget>[
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _reasonCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Reason for correction',
                                hintText: 'Preserved in revision history',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(top: BorderSide(color: theme.colorScheme.outline)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: <Widget>[
                  OutlinedButton(
                    onPressed:
                        _fieldIndex == 0
                            ? () => setState(() => _step = 0)
                            : () => setState(() {
                              _fieldIndex--;
                              _loadFieldIntoInputs(
                                tpl.fields[_fieldIndex],
                                recorded,
                              );
                            }),
                    child: const Text('Previous'),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => _advance(tpl, recorded),
                    child: const Text('Skip'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed:
                        _isSaving
                            ? null
                            : () => unawaited(
                              _saveCurrentFieldAndAdvance(
                                c: c,
                                tpl: tpl,
                                field: field,
                                recorded: recorded,
                              ),
                            ),
                    child: Text(
                      _fieldIndex + 1 < tpl.fields.length
                          ? 'Save & next'
                          : 'Save & review',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryStep(
    BuildContext context,
    Case c,
    TemplateWithFields tpl,
    List<Measurement> recorded,
  ) {
    final ThemeData theme = Theme.of(context);
    final bool showBilateral =
        c.laterality == 'bilateral' ||
        (recorded.any((m) => m.laterality == 'right') &&
            recorded.any((m) => m.laterality == 'left'));

    final Set<String> names = <String>{
      for (final f in tpl.fields) f.label,
      for (final m in recorded) m.measurementName,
    };

    String formatMeasurement(Measurement? m) {
      if (m == null) return '—';
      if (m.numericValue != null) {
        final double display = UnitConverter.convert(
          value: m.numericValue!,
          fromUnit: m.canonicalUnit,
          toUnit: m.displayUnit,
        );
        return '${UnitConverter.formatValue(display)} ${m.displayUnit}';
      }
      return m.textValue ?? '—';
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (c.laterality == 'bilateral') ...<Widget>[
                Wrap(
                  spacing: 10,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _activeSide = 'right';
                          _fieldIndex = 0;
                          _step = 1;
                          _loadFieldIntoInputs(tpl.fields.first, recorded);
                        });
                      },
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Measure Right'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _activeSide = 'left';
                          _fieldIndex = 0;
                          _step = 1;
                          _loadFieldIntoInputs(tpl.fields.first, recorded);
                        });
                      },
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Measure Left'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              if (showBilateral)
                ClinicalCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Bilateral comparison',
                        style: theme.textTheme.titleMedium,
                      ),
                      const Divider(height: 20),
                      Row(
                        children: <Widget>[
                          Expanded(
                            flex: 3,
                            child: Text(
                              'Measurement',
                              style: theme.textTheme.labelMedium,
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'Right',
                              textAlign: TextAlign.end,
                              style: theme.textTheme.labelMedium,
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'Left',
                              textAlign: TextAlign.end,
                              style: theme.textTheme.labelMedium,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 12),
                      ...names.map((String name) {
                        final Measurement? r = _findExisting(
                          recorded,
                          name,
                          'right',
                        );
                        final Measurement? l = _findExisting(
                          recorded,
                          name,
                          'left',
                        );
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: <Widget>[
                              Expanded(flex: 3, child: Text(name)),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  formatMeasurement(r),
                                  textAlign: TextAlign.end,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    fontFeatures: AppTypography.tabularFigures,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  formatMeasurement(l),
                                  textAlign: TextAlign.end,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    fontFeatures: AppTypography.tabularFigures,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              if (showBilateral) const SizedBox(height: 16),
              ClinicalCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Recorded measurements (${recorded.length})',
                      style: theme.textTheme.titleMedium,
                    ),
                    const Divider(height: 20),
                    if (recorded.isEmpty)
                      const Text('No measurements saved yet.')
                    else
                      ...recorded.map((Measurement m) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(m.measurementName),
                          subtitle: Text(
                            '${m.laterality} • v${m.revision} • ${formatMeasurement(m)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontFeatures: AppTypography.tabularFigures,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              IconButton(
                                tooltip: 'Revision history',
                                icon: const Icon(Icons.history_rounded),
                                onPressed:
                                    () => unawaited(_showHistorySheet(m)),
                              ),
                              IconButton(
                                tooltip: 'Edit measurement',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () {
                                  final int idx = tpl.fields.indexWhere(
                                    (f) => f.label == m.measurementName,
                                  );
                                  if (idx >= 0) {
                                    setState(() {
                                      _activeSide = m.laterality;
                                      _fieldIndex = idx;
                                      _step = 1;
                                      _loadFieldIntoInputs(
                                        tpl.fields[idx],
                                        recorded,
                                      );
                                    });
                                  }
                                },
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
