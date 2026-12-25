import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../shared/themes/app_colors.dart';
import '../../measurements/domain/measurement_models.dart';
import '../../measurements/presentation/measurement_providers.dart';

/// Administrative builder for creating and versioning measurement templates.
class TemplateBuilderScreen extends ConsumerStatefulWidget {
  const TemplateBuilderScreen({super.key, this.templateId});

  final String? templateId;
  bool get isEditing => templateId != null;

  @override
  ConsumerState<TemplateBuilderScreen> createState() =>
      _TemplateBuilderScreenState();
}

class _TemplateBuilderScreenState extends ConsumerState<TemplateBuilderScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _authorCtrl = TextEditingController();
  final TextEditingController _sourceCtrl = TextEditingController();
  final TextEditingController _changelogCtrl = TextEditingController();

  String _domain = DeviceDomain.orthotics.value;
  String _region = AnatomicalRegion.lowerLimb.value;
  String _laterality = Laterality.bilateral.value;
  String _versionLabel = '0.1.0-draft';
  int _nextVersionNumber = 1;
  String _reviewStatus = 'draft';
  final List<TemplateFieldDraft> _fields = <TemplateFieldDraft>[];

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _authorCtrl.dispose();
    _sourceCtrl.dispose();
    _changelogCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      if (widget.isEditing) {
        final TemplateWithFields? loaded = await ref
            .read(measurementRepositoryProvider)
            .getTemplateWithFields(widget.templateId!);
        if (!mounted) return;
        if (loaded != null) {
          _nameCtrl.text = loaded.template.name;
          _authorCtrl.text = loaded.template.authorName ?? '';
          _sourceCtrl.text = loaded.template.sourceRef ?? '';
          _domain = loaded.template.domain;
          _region = loaded.template.anatomicalRegion;
          _laterality = loaded.template.applicableLaterality;
          _reviewStatus = loaded.template.reviewStatus;
          _nextVersionNumber = loaded.version.versionNumber + 1;
          _versionLabel = '0.$_nextVersionNumber.0-draft';
          for (final f in loaded.fields) {
            _fields.add(
              TemplateFieldDraft(
                code: f.code,
                label: f.label,
                measurementType: f.measurementType,
                measurementMethod: f.measurementMethod,
                canonicalUnit: f.canonicalUnit,
                isRequired: f.isRequired,
                patientPosition: f.patientPosition,
                landmarkCode: f.landmarkCode,
                instructions: f.instructions,
              ),
            );
          }
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _addFieldDialog() async {
    final TextEditingController labelCtrl = TextEditingController();
    final TextEditingController codeCtrl = TextEditingController();
    final TextEditingController posCtrl = TextEditingController();
    final TextEditingController landmarkCtrl = TextEditingController();
    final TextEditingController instCtrl = TextEditingController();
    MeasurementType type = MeasurementType.circumference;
    MeasurementMethod method = MeasurementMethod.measuringTape;
    String canonicalUnit = 'mm';
    bool isRequired = true;

    final bool? added = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setLocal) {
            return AlertDialog(
              title: const Text('Add measurement field'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextFormField(
                      controller: labelCtrl,
                      decoration: const InputDecoration(labelText: 'Label *'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: codeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Code (optional)',
                        hintText: 'e.g. CALF_CIRC',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<MeasurementType>(
                      isExpanded: true,
                      initialValue: type,
                      decoration: const InputDecoration(labelText: 'Type'),
                      items:
                          MeasurementType.values
                              .map(
                                (t) => DropdownMenuItem<MeasurementType>(
                                  value: t,
                                  child: Text(t.label),
                                ),
                              )
                              .toList(),
                      onChanged: (MeasurementType? v) {
                        if (v == null) return;
                        setLocal(() {
                          type = v;
                          canonicalUnit =
                              !v.isNumeric
                                  ? 'text'
                                  : (v == MeasurementType.angle ||
                                      v == MeasurementType.rangeOfMotion)
                                  ? 'deg'
                                  : 'mm';
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<MeasurementMethod>(
                      isExpanded: true,
                      initialValue: method,
                      decoration: const InputDecoration(labelText: 'Method'),
                      items:
                          MeasurementMethod.values
                              .map(
                                (m) => DropdownMenuItem<MeasurementMethod>(
                                  value: m,
                                  child: Text(m.label),
                                ),
                              )
                              .toList(),
                      onChanged: (MeasurementMethod? v) {
                        if (v != null) setLocal(() => method = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: posCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Patient position',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: landmarkCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Landmark code (3D link)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: instCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Instructions',
                      ),
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: isRequired,
                      onChanged: (bool v) => setLocal(() => isRequired = v),
                      title: const Text('Required field'),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Add field'),
                ),
              ],
            );
          },
        );
      },
    );

    final String label = labelCtrl.text.trim();
    final String code =
        codeCtrl.text.trim().isEmpty
            ? label.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
            : codeCtrl.text.trim();
    final String pos = posCtrl.text.trim();
    final String landmark = landmarkCtrl.text.trim();
    final String inst = instCtrl.text.trim();
    labelCtrl.dispose();
    codeCtrl.dispose();
    posCtrl.dispose();
    landmarkCtrl.dispose();
    instCtrl.dispose();

    if (added == true && label.isNotEmpty) {
      setState(() {
        _fields.add(
          TemplateFieldDraft(
            code: code,
            label: label,
            measurementType: type.value,
            measurementMethod: method.value,
            canonicalUnit: canonicalUnit,
            isRequired: isRequired,
            patientPosition: pos.isEmpty ? null : pos,
            landmarkCode: landmark.isEmpty ? null : landmark,
            instructions: inst.isEmpty ? null : inst,
          ),
        );
      });
    }
  }

  void _moveField(int index, int delta) {
    final int target = index + delta;
    if (target < 0 || target >= _fields.length) return;
    setState(() {
      final TemplateFieldDraft item = _fields.removeAt(index);
      _fields.insert(target, item);
    });
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_fields.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one measurement field.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final repo = ref.read(measurementRepositoryProvider);
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();

      if (widget.isEditing) {
        await repo.createTemplateRevision(
          templateId: widget.templateId!,
          versionLabel: _versionLabel,
          changelog: _changelogCtrl.text,
          fields: _fields,
        );
        if (mounted) {
          messenger.showSnackBar(
            SnackBar(content: Text('Saved revision v$_nextVersionNumber')),
          );
          context.go('/templates');
        }
      } else {
        await repo.createTemplate(
          name: _nameCtrl.text,
          domain: _domain,
          anatomicalRegion: _region,
          applicableLaterality: _laterality,
          authorName: _authorCtrl.text,
          sourceRef: _sourceCtrl.text,
          fields: _fields,
        );
        if (mounted) {
          messenger.showSnackBar(
            const SnackBar(content: Text('Created DRAFT template offline')),
          );
          context.go('/templates');
        }
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _archive() async {
    if (!widget.isEditing) return;
    await ref
        .read(measurementRepositoryProvider)
        .archiveTemplate(widget.templateId!);
    if (mounted) {
      context.go('/templates');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditing ? 'Template revision' : 'New template (DRAFT)',
        ),
        leading: IconButton(
          tooltip: 'Back to templates',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/templates'),
        ),
        actions: <Widget>[
          if (widget.isEditing && _reviewStatus != 'archived')
            IconButton(
              tooltip: 'Archive template',
              icon: const Icon(Icons.archive_outlined),
              onPressed: () => unawaited(_archive()),
            ),
        ],
      ),
      body:
          _isLoading
              ? const ClinicalLoadingState(label: 'Loading template...')
              : SafeArea(
                top: false,
                child: Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            ClinicalCard(
                              borderColor: AppColors.statusWarning.withValues(
                                alpha: 0.4,
                              ),
                              backgroundColor: AppColors.statusWarning
                                  .withValues(alpha: 0.06),
                              padding: const EdgeInsets.all(12),
                              child: Text(
                                widget.isEditing
                                    ? 'Saving creates immutable revision v$_nextVersionNumber ($_versionLabel). Existing patient records keep their original template version.'
                                    : 'New templates always start as DRAFT and cannot be labelled clinically reviewed until verified by a qualified P&O clinician.',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ClinicalCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Template metadata',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _nameCtrl,
                                    enabled: !widget.isEditing,
                                    decoration: const InputDecoration(
                                      labelText: 'Template name *',
                                    ),
                                    validator:
                                        (String? v) =>
                                            v == null || v.trim().isEmpty
                                                ? 'Enter template name'
                                                : null,
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          isExpanded: true,
                                          initialValue: _domain,
                                          decoration: const InputDecoration(
                                            labelText: 'Domain',
                                          ),
                                          items:
                                              DeviceDomain.values
                                                  .map(
                                                    (d) => DropdownMenuItem<
                                                      String
                                                    >(
                                                      value: d.value,
                                                      child: Text(d.label),
                                                    ),
                                                  )
                                                  .toList(),
                                          onChanged:
                                              widget.isEditing
                                                  ? null
                                                  : (String? v) {
                                                    if (v != null) {
                                                      setState(
                                                        () => _domain = v,
                                                      );
                                                    }
                                                  },
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          isExpanded: true,
                                          initialValue: _region,
                                          decoration: const InputDecoration(
                                            labelText: 'Region',
                                          ),
                                          items:
                                              AnatomicalRegion.values
                                                  .map(
                                                    (r) => DropdownMenuItem<
                                                      String
                                                    >(
                                                      value: r.value,
                                                      child: Text(r.label),
                                                    ),
                                                  )
                                                  .toList(),
                                          onChanged:
                                              widget.isEditing
                                                  ? null
                                                  : (String? v) {
                                                    if (v != null) {
                                                      setState(
                                                        () => _region = v,
                                                      );
                                                    }
                                                  },
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (widget.isEditing) ...<Widget>[
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _changelogCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Revision changelog',
                                      ),
                                    ),
                                  ] else ...<Widget>[
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _authorCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Author / contributor',
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _sourceCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Source / reference note',
                                      ),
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
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          'Measurement sequence (${_fields.length})',
                                          style: theme.textTheme.titleMedium,
                                        ),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed:
                                            () => unawaited(_addFieldDialog()),
                                        icon: const Icon(
                                          Icons.add_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Add field'),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 20),
                                  if (_fields.isEmpty)
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      child: Text(
                                        'No fields added yet. Tap "Add field" to configure the sequence.',
                                      ),
                                    )
                                  else
                                    ..._fields.asMap().entries.map((entry) {
                                      final int idx = entry.key;
                                      final TemplateFieldDraft f = entry.value;
                                      return ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: CircleAvatar(
                                          radius: 14,
                                          child: Text('${idx + 1}'),
                                        ),
                                        title: Text(
                                          '${f.label}${f.isRequired ? ' *' : ''}',
                                        ),
                                        subtitle: Text(
                                          '${MeasurementType.fromValue(f.measurementType).label} • ${MeasurementMethod.fromValue(f.measurementMethod).label} • ${f.canonicalUnit}',
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            IconButton(
                                              tooltip: 'Move up',
                                              icon: const Icon(
                                                Icons.arrow_upward_rounded,
                                                size: 18,
                                              ),
                                              onPressed:
                                                  idx == 0
                                                      ? null
                                                      : () =>
                                                          _moveField(idx, -1),
                                            ),
                                            IconButton(
                                              tooltip: 'Move down',
                                              icon: const Icon(
                                                Icons.arrow_downward_rounded,
                                                size: 18,
                                              ),
                                              onPressed:
                                                  idx == _fields.length - 1
                                                      ? null
                                                      : () =>
                                                          _moveField(idx, 1),
                                            ),
                                            IconButton(
                                              tooltip: 'Remove field',
                                              icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                size: 18,
                                              ),
                                              onPressed:
                                                  () => setState(
                                                    () => _fields.removeAt(idx),
                                                  ),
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
                  ),
                ),
              ),
      bottomNavigationBar:
          _isLoading
              ? null
              : DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(
                    top: BorderSide(color: theme.colorScheme.outline),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        OutlinedButton(
                          onPressed:
                              _isSaving ? null : () => context.go('/templates'),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          onPressed: _isSaving ? null : _save,
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: Text(
                            _isSaving
                                ? 'Saving...'
                                : widget.isEditing
                                ? 'Save revision'
                                : 'Save template',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
    );
  }
}
