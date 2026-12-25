import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../core/widgets/offline_status_banner.dart';
import '../../../database/daos/patients_dao.dart';
import '../../../database/database.dart';
import '../../../shared/themes/app_typography.dart';
import '../../patients/presentation/patient_providers.dart';
import '../domain/case_form_data.dart';
import 'case_providers.dart';

/// Create / edit clinical case screen with dynamic device design attributes.
class CaseFormScreen extends ConsumerStatefulWidget {
  const CaseFormScreen({super.key, this.caseId, this.initialPatientId});

  final String? caseId;
  final String? initialPatientId;

  bool get isEditing => caseId != null;

  @override
  ConsumerState<CaseFormScreen> createState() => _CaseFormScreenState();
}

class _CaseFormScreenState extends ConsumerState<CaseFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _diagnosisCtrl = TextEditingController();
  final TextEditingController _referralCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  String? _selectedPatientId;
  String _domain = DeviceDomain.prosthetics.value;
  String _region = AnatomicalRegion.lowerLimb.value;
  String? _selectedDeviceId;
  String? _existingDeviceSnapshot;
  String _laterality = Laterality.right.value;
  String _priority = CasePriority.routine.value;
  String? _clinicianId = PatientWorkspaceDefaults.defaultClinicianId;
  final Map<String, String> _designValues = <String, String>{};
  final Map<String, TextEditingController> _designTextCtrls =
      <String, TextEditingController>{};

  String? _jobNumberPreview;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedPatientId = widget.initialPatientId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _initForm());
  }

  @override
  void dispose() {
    _diagnosisCtrl.dispose();
    _referralCtrl.dispose();
    _notesCtrl.dispose();
    for (final TextEditingController c in _designTextCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _initForm() async {
    final caseRepo = ref.read(caseRepositoryProvider);
    try {
      if (widget.isEditing) {
        final Case? existing = await caseRepo.getCaseById(widget.caseId!);
        if (!mounted) return;
        if (existing != null) {
          _selectedPatientId = existing.patientId;
          _jobNumberPreview = existing.jobNumber;
          _domain = existing.domain;
          _region = existing.anatomicalRegion;
          _selectedDeviceId = existing.deviceId;
          _existingDeviceSnapshot = existing.deviceNameSnapshot;
          _laterality = existing.laterality;
          _priority = existing.priority;
          _clinicianId = existing.clinicianId;
          _diagnosisCtrl.text = existing.diagnosis ?? '';
          _referralCtrl.text = existing.referralInfo ?? '';
          _notesCtrl.text = existing.notes ?? '';
          try {
            final Object? decoded = jsonDecode(existing.designJson);
            if (decoded is Map<String, Object?>) {
              for (final MapEntry<String, Object?> e in decoded.entries) {
                final String val = e.value?.toString() ?? '';
                _designValues[e.key] = val;
              }
            }
          } catch (_) {
            // Keep empty map if JSON is unreadable.
          }
        }
      } else if (_selectedPatientId != null) {
        _jobNumberPreview = await caseRepo.previewNextJobNumber(
          _selectedPatientId!,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _onPatientChanged(String? patientId) async {
    setState(() {
      _selectedPatientId = patientId;
      _jobNumberPreview = null;
    });
    if (patientId != null && !widget.isEditing) {
      final String preview = await ref
          .read(caseRepositoryProvider)
          .previewNextJobNumber(patientId);
      if (mounted && _selectedPatientId == patientId) {
        setState(() => _jobNumberPreview = preview);
      }
    }
  }

  TextEditingController _textCtrlFor(String key) {
    return _designTextCtrls.putIfAbsent(
      key,
      () => TextEditingController(text: _designValues[key] ?? ''),
    );
  }

  Future<void> _save(List<Device> allDevices) async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedPatientId == null || _selectedPatientId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a patient for this case.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      String? snapshot = _existingDeviceSnapshot;
      if (_selectedDeviceId != null) {
        for (final Device d in allDevices) {
          if (d.id == _selectedDeviceId) {
            snapshot = d.name;
            break;
          }
        }
      }

      for (final MapEntry<String, TextEditingController> entry
          in _designTextCtrls.entries) {
        _designValues[entry.key] = entry.value.text.trim();
      }

      final CaseFormData data = CaseFormData(
        patientId: _selectedPatientId!,
        domain: _domain,
        anatomicalRegion: _region,
        deviceId: _selectedDeviceId,
        deviceNameSnapshot: snapshot,
        designAttributes: Map<String, String>.from(_designValues),
        laterality: _laterality,
        diagnosis: _diagnosisCtrl.text,
        referralInfo: _referralCtrl.text,
        clinicianId: _clinicianId,
        priority: _priority,
        notes: _notesCtrl.text,
      );

      final repo = ref.read(caseRepositoryProvider);
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();

      if (widget.isEditing) {
        final Case updated = await repo.updateCase(
          caseId: widget.caseId!,
          data: data,
        );
        if (mounted) {
          messenger.showSnackBar(
            SnackBar(content: Text('Updated ${updated.jobNumber}')),
          );
          context.go('/cases/${updated.id}');
        }
      } else {
        final Case created = await repo.createCase(data);
        if (mounted) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                'Created case ${created.jobNumber} (saved offline)',
              ),
            ),
          );
          context.go('/cases/${created.id}');
        }
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save case: $err')));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool isTwoCol = width >= 720;

    final List<PatientListItem> patients =
        ref.watch(patientListProvider).valueOrNull ?? const <PatientListItem>[];
    final List<DeviceCategory> categories =
        ref.watch(deviceCategoriesProvider(false)).valueOrNull ??
        const <DeviceCategory>[];
    final List<Device> allDevices =
        ref.watch(allDevicesProvider(false)).valueOrNull ?? const <Device>[];

    final Set<String> matchingCatIds = <String>{
      for (final DeviceCategory c in categories)
        if (c.domain == _domain && c.anatomicalRegion == _region) c.id,
    };
    final List<Device> filteredDevices =
        allDevices
            .where((Device d) => matchingCatIds.contains(d.categoryId))
            .toList();

    Device? selectedDevice;
    if (_selectedDeviceId != null) {
      for (final Device d in allDevices) {
        if (d.id == _selectedDeviceId) {
          selectedDevice = d;
          break;
        }
      }
    }

    final List<DeviceDesignAttributeSpec> designSpecs =
        selectedDevice != null
            ? DeviceDesignAttributeSpec.parseSchema(
              selectedDevice.designAttributesSchemaJson,
            )
            : const <DeviceDesignAttributeSpec>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit case' : 'Create case'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (widget.isEditing) {
              context.go('/cases/${widget.caseId}');
            } else {
              context.go('/cases');
            }
          },
        ),
        actions: <Widget>[
          if (width < 1024)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: OfflineStatusBanner(),
            ),
        ],
      ),
      body:
          _isLoading
              ? const ClinicalLoadingState(label: 'Loading case form...')
              : SafeArea(
                top: false,
                child: Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      isTwoCol ? 24 : 16,
                      12,
                      isTwoCol ? 24 : 16,
                      24,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            ClinicalCard(
                              padding: const EdgeInsets.all(14),
                              backgroundColor: theme
                                  .colorScheme
                                  .primaryContainer
                                  .withValues(alpha: 0.6),
                              borderColor: theme.colorScheme.primary.withValues(
                                alpha: 0.35,
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.assignment_outlined,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          widget.isEditing
                                              ? 'Job number (immutable)'
                                              : 'Auto-assigned job number',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _jobNumberPreview ??
                                              'Select a patient to preview',
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                                color:
                                                    theme.colorScheme.primary,
                                                fontFeatures:
                                                    AppTypography
                                                        .tabularFigures,
                                              ),
                                        ),
                                      ],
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
                                    'Patient & device classification',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 14),
                                  DropdownButtonFormField<String?>(
                                    isExpanded: true,
                                    initialValue:
                                        patients.any(
                                              (p) =>
                                                  p.patient.id ==
                                                  _selectedPatientId,
                                            )
                                            ? _selectedPatientId
                                            : null,
                                    decoration: const InputDecoration(
                                      labelText: 'Patient *',
                                    ),
                                    items:
                                        patients
                                            .map(
                                              (p) => DropdownMenuItem<String?>(
                                                value: p.patient.id,
                                                child: Text(
                                                  '${p.patient.fullName} (${p.patient.patientNumber})',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                    onChanged:
                                        widget.isEditing
                                            ? null
                                            : _onPatientChanged,
                                    validator:
                                        (String? v) =>
                                            v == null || v.isEmpty
                                                ? 'Select a patient'
                                                : null,
                                  ),
                                  const SizedBox(height: 14),
                                  _pair(
                                    isTwoCol,
                                    DropdownButtonFormField<String>(
                                      isExpanded: true,
                                      initialValue: _domain,
                                      decoration: const InputDecoration(
                                        labelText: 'Category',
                                      ),
                                      items:
                                          DeviceDomain.values
                                              .map(
                                                (d) => DropdownMenuItem<String>(
                                                  value: d.value,
                                                  child: Text(d.label),
                                                ),
                                              )
                                              .toList(),
                                      onChanged: (String? v) {
                                        if (v == null) return;
                                        setState(() {
                                          _domain = v;
                                          _selectedDeviceId = null;
                                        });
                                      },
                                    ),
                                    DropdownButtonFormField<String>(
                                      isExpanded: true,
                                      initialValue: _region,
                                      decoration: const InputDecoration(
                                        labelText: 'Anatomical region',
                                      ),
                                      items:
                                          AnatomicalRegion.values
                                              .map(
                                                (r) => DropdownMenuItem<String>(
                                                  value: r.value,
                                                  child: Text(r.label),
                                                ),
                                              )
                                              .toList(),
                                      onChanged: (String? v) {
                                        if (v == null) return;
                                        setState(() {
                                          _region = v;
                                          _selectedDeviceId = null;
                                        });
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  _pair(
                                    isTwoCol,
                                    DropdownButtonFormField<String?>(
                                      isExpanded: true,
                                      initialValue:
                                          filteredDevices.any(
                                                (d) =>
                                                    d.id == _selectedDeviceId,
                                              )
                                              ? _selectedDeviceId
                                              : null,
                                      decoration: const InputDecoration(
                                        labelText: 'Device type',
                                      ),
                                      items: <DropdownMenuItem<String?>>[
                                        const DropdownMenuItem<String?>(
                                          value: null,
                                          child: Text('Select device...'),
                                        ),
                                        ...filteredDevices.map(
                                          (Device d) =>
                                              DropdownMenuItem<String?>(
                                                value: d.id,
                                                child: Text(
                                                  d.name,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                        ),
                                      ],
                                      onChanged: (String? v) {
                                        setState(() {
                                          _selectedDeviceId = v;
                                          _designValues.clear();
                                          for (final c
                                              in _designTextCtrls.values) {
                                            c.dispose();
                                          }
                                          _designTextCtrls.clear();
                                        });
                                      },
                                    ),
                                    DropdownButtonFormField<String>(
                                      isExpanded: true,
                                      initialValue: _laterality,
                                      decoration: const InputDecoration(
                                        labelText: 'Laterality',
                                      ),
                                      items:
                                          Laterality.values
                                              .map(
                                                (l) => DropdownMenuItem<String>(
                                                  value: l.value,
                                                  child: Text(l.label),
                                                ),
                                              )
                                              .toList(),
                                      onChanged: (String? v) {
                                        if (v != null) {
                                          setState(() => _laterality = v);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (designSpecs.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 16),
                              ClinicalCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'Design characteristics',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Configured dynamically from the selected device specification.',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: 14),
                                    ...designSpecs.map((
                                      DeviceDesignAttributeSpec spec,
                                    ) {
                                      if (spec.options.isEmpty) {
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 12,
                                          ),
                                          child: TextFormField(
                                            controller: _textCtrlFor(spec.key),
                                            decoration: InputDecoration(
                                              labelText: spec.label,
                                            ),
                                          ),
                                        );
                                      }
                                      final String? current =
                                          _designValues[spec.key];
                                      final String? safeVal =
                                          current != null &&
                                                  spec.options.contains(current)
                                              ? current
                                              : null;
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 12,
                                        ),
                                        child: DropdownButtonFormField<String?>(
                                          isExpanded: true,
                                          initialValue: safeVal,
                                          decoration: InputDecoration(
                                            labelText: spec.label,
                                          ),
                                          items: <DropdownMenuItem<String?>>[
                                            const DropdownMenuItem<String?>(
                                              value: null,
                                              child: Text('Not specified'),
                                            ),
                                            ...spec.options.map(
                                              (String opt) =>
                                                  DropdownMenuItem<String?>(
                                                    value: opt,
                                                    child: Text(
                                                      opt,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                            ),
                                          ],
                                          onChanged: (String? v) {
                                            setState(() {
                                              if (v == null) {
                                                _designValues.remove(spec.key);
                                              } else {
                                                _designValues[spec.key] = v;
                                              }
                                            });
                                          },
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            ClinicalCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Clinical details',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _diagnosisCtrl,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                      labelText: 'Clinical diagnosis',
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  _pair(
                                    isTwoCol,
                                    DropdownButtonFormField<String>(
                                      isExpanded: true,
                                      initialValue: _priority,
                                      decoration: const InputDecoration(
                                        labelText: 'Priority',
                                      ),
                                      items:
                                          CasePriority.values
                                              .map(
                                                (p) => DropdownMenuItem<String>(
                                                  value: p.value,
                                                  child: Text(p.label),
                                                ),
                                              )
                                              .toList(),
                                      onChanged: (String? v) {
                                        if (v != null) {
                                          setState(() => _priority = v);
                                        }
                                      },
                                    ),
                                    TextFormField(
                                      controller: _referralCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Referral information',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _notesCtrl,
                                    maxLines: 3,
                                    decoration: const InputDecoration(
                                      labelText: 'Case notes',
                                    ),
                                  ),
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
                    padding: EdgeInsets.symmetric(
                      horizontal: isTwoCol ? 24 : 16,
                      vertical: 12,
                    ),
                    child: Center(
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: <Widget>[
                            OutlinedButton(
                              onPressed:
                                  _isSaving
                                      ? null
                                      : () {
                                        if (widget.isEditing) {
                                          context.go('/cases/${widget.caseId}');
                                        } else {
                                          context.go('/cases');
                                        }
                                      },
                              child: const Text('Cancel'),
                            ),
                            const SizedBox(width: 12),
                            FilledButton.icon(
                              onPressed:
                                  _isSaving ? null : () => _save(allDevices),
                              icon: Icon(
                                _isSaving
                                    ? Icons.hourglass_top_rounded
                                    : Icons.save_outlined,
                                size: 18,
                              ),
                              label: Text(
                                _isSaving
                                    ? 'Saving...'
                                    : widget.isEditing
                                    ? 'Save changes'
                                    : 'Save case',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
    );
  }

  Widget _pair(bool isTwoCol, Widget first, Widget second) {
    if (isTwoCol) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: first),
          const SizedBox(width: 12),
          Expanded(child: second),
        ],
      );
    }
    return Column(
      children: <Widget>[first, const SizedBox(height: 14), second],
    );
  }
}
