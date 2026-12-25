import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/utilities/age_calculator.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../core/widgets/offline_status_banner.dart';
import '../../../database/daos/patients_dao.dart';
import '../../../database/database.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import '../domain/patient_form_data.dart';
import 'patient_providers.dart';

/// Registration and edit screen for patient master records (Part 5.1).
///
/// Only full name is required so incomplete registrations are supported.
class PatientFormScreen extends ConsumerStatefulWidget {
  const PatientFormScreen({super.key, this.patientId});

  /// When non-null, loads and edits the existing patient record.
  final String? patientId;

  bool get isEditing => patientId != null;

  @override
  ConsumerState<PatientFormScreen> createState() => _PatientFormScreenState();
}

class _PatientFormScreenState extends ConsumerState<PatientFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _fullNameCtrl = TextEditingController();
  final TextEditingController _mobileCtrl = TextEditingController();
  final TextEditingController _altPhoneCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _addressCtrl = TextEditingController();
  final TextEditingController _emergencyCtrl = TextEditingController();
  final TextEditingController _heightCtrl = TextEditingController();
  final TextEditingController _weightCtrl = TextEditingController();
  final TextEditingController _occupationCtrl = TextEditingController();
  final TextEditingController _medicalCtrl = TextEditingController();
  final TextEditingController _surgicalCtrl = TextEditingController();
  final TextEditingController _existingDevicesCtrl = TextEditingController();
  final TextEditingController _allergiesCtrl = TextEditingController();
  final TextEditingController _refClinicianCtrl = TextEditingController();
  final TextEditingController _refHospitalCtrl = TextEditingController();

  DateTime? _dateOfBirth;
  DateTime _registrationDate = DateTime.now();
  String? _sex;
  String? _dominantHand;
  String? _assignedClinicianId = PatientWorkspaceDefaults.defaultClinicianId;
  bool _dataConsent = false;
  bool _photoConsent = false;
  bool _aiConsent = false;

  String? _previewPatientNumber;
  String? _existingPatientNumber;
  bool _isLoadingInitial = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initializeForm());
  }

  Future<void> _initializeForm() async {
    final repo = ref.read(patientRepositoryProvider);
    try {
      if (widget.isEditing) {
        final Patient? patient = await repo.getPatientById(widget.patientId!);
        final List<PatientConsent> consents = await repo.getPatientConsents(
          widget.patientId!,
        );
        if (!mounted) return;
        if (patient != null) {
          _existingPatientNumber = patient.patientNumber;
          _fullNameCtrl.text = patient.fullName;
          _dateOfBirth = patient.dateOfBirth?.toLocal();
          _registrationDate = patient.registrationDate.toLocal();
          _sex = patient.sex;
          _mobileCtrl.text = patient.mobileNumber ?? '';
          _altPhoneCtrl.text = patient.altPhone ?? '';
          _emailCtrl.text = patient.email ?? '';
          _addressCtrl.text = patient.address ?? '';
          _emergencyCtrl.text = patient.emergencyContact ?? '';
          _heightCtrl.text =
              patient.heightCm != null ? _formatNum(patient.heightCm!) : '';
          _weightCtrl.text =
              patient.weightKg != null ? _formatNum(patient.weightKg!) : '';
          _dominantHand = patient.dominantHand;
          _occupationCtrl.text = patient.occupation ?? '';
          _medicalCtrl.text = patient.medicalHistory ?? '';
          _surgicalCtrl.text = patient.surgicalHistory ?? '';
          _existingDevicesCtrl.text = patient.existingDevices ?? '';
          _allergiesCtrl.text = patient.allergies ?? '';
          _refClinicianCtrl.text = patient.referringClinician ?? '';
          _refHospitalCtrl.text = patient.referralHospital ?? '';
          _assignedClinicianId = patient.assignedClinicianId;
        }
        for (final PatientConsent c in consents) {
          final bool active = c.granted && c.revokedAt == null;
          if (c.consentType == ConsentType.dataProcessing.value) {
            _dataConsent = active;
          } else if (c.consentType == ConsentType.photography.value) {
            _photoConsent = active;
          } else if (c.consentType == ConsentType.aiProcessing.value) {
            _aiConsent = active;
          }
        }
      } else {
        final String preview = await repo.previewNextPatientNumber(
          registrationDate: _registrationDate,
        );
        if (mounted) {
          _previewPatientNumber = preview;
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingInitial = false);
      }
    }
  }

  String _formatNum(double value) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _mobileCtrl.dispose();
    _altPhoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _emergencyCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _occupationCtrl.dispose();
    _medicalCtrl.dispose();
    _surgicalCtrl.dispose();
    _existingDevicesCtrl.dispose();
    _allergiesCtrl.dispose();
    _refClinicianCtrl.dispose();
    _refHospitalCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(now.year - 30, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Select date of birth',
    );
    if (picked != null && mounted) {
      setState(() => _dateOfBirth = picked);
    }
  }

  Future<void> _pickRegistrationDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _registrationDate,
      firstDate: DateTime(2000),
      lastDate: now.add(const Duration(days: 1)),
      helpText: 'Select registration date',
    );
    if (picked != null && mounted) {
      setState(() => _registrationDate = picked);
      if (!widget.isEditing) {
        final String preview = await ref
            .read(patientRepositoryProvider)
            .previewNextPatientNumber(registrationDate: picked);
        if (mounted) {
          setState(() => _previewPatientNumber = preview);
        }
      }
    }
  }

  String? _validateOptionalPositiveNumber(String? raw, String label) {
    final String value = (raw ?? '').trim();
    if (value.isEmpty) return null;
    final double? parsed = double.tryParse(value);
    if (parsed == null || parsed <= 0) {
      return 'Enter a valid $label';
    }
    return null;
  }

  String? _validateOptionalEmail(String? raw) {
    final String value = (raw ?? '').trim();
    if (value.isEmpty) return null;
    if (!value.contains('@') || !value.contains('.')) {
      return 'Enter a valid email address';
    }
    return null;
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    try {
      final PatientFormData data = PatientFormData(
        fullName: _fullNameCtrl.text.trim(),
        dateOfBirth: _dateOfBirth,
        sex: _sex,
        mobileNumber: _mobileCtrl.text,
        altPhone: _altPhoneCtrl.text,
        email: _emailCtrl.text,
        address: _addressCtrl.text,
        emergencyContact: _emergencyCtrl.text,
        heightCm: double.tryParse(_heightCtrl.text.trim()),
        weightKg: double.tryParse(_weightCtrl.text.trim()),
        dominantHand: _dominantHand,
        occupation: _occupationCtrl.text,
        medicalHistory: _medicalCtrl.text,
        surgicalHistory: _surgicalCtrl.text,
        existingDevices: _existingDevicesCtrl.text,
        allergies: _allergiesCtrl.text,
        registrationDate: _registrationDate,
        referringClinician: _refClinicianCtrl.text,
        referralHospital: _refHospitalCtrl.text,
        assignedClinicianId: _assignedClinicianId,
        dataProcessingConsent: _dataConsent,
        photographyConsent: _photoConsent,
        aiProcessingConsent: _aiConsent,
      );

      final repo = ref.read(patientRepositoryProvider);
      if (widget.isEditing) {
        final Patient updated = await repo.updatePatient(
          patientId: widget.patientId!,
          data: data,
        );
        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          messenger.clearSnackBars();
          messenger.showSnackBar(
            SnackBar(
              content: Text('Updated ${updated.patientNumber} (saved offline)'),
            ),
          );
          context.go('/patients/${updated.id}');
        }
      } else {
        final Patient created = await repo.createPatient(data);
        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          messenger.clearSnackBars();
          messenger.showSnackBar(
            SnackBar(
              content: Text('Patient ${created.patientNumber} saved offline'),
            ),
          );
          context.go('/patients/${created.id}');
        }
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save patient: $err')));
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
    final AsyncValue<List<Profile>> cliniciansAsync = ref.watch(
      activeCliniciansProvider,
    );
    final String? ageLabel = AgeCalculator.calculate(_dateOfBirth);
    final DateFormat dateFmt = DateFormat('d MMM yyyy');

    final String idBannerLabel =
        widget.isEditing
            ? (_existingPatientNumber ?? 'Loading...')
            : (_previewPatientNumber ?? 'Generating...');

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit patient' : 'Register patient'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (widget.isEditing) {
              context.go('/patients/${widget.patientId}');
            } else {
              context.go('/patients');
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
          _isLoadingInitial
              ? const ClinicalLoadingState(label: 'Preparing patient form...')
              : SafeArea(
                top: false,
                child: Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      isTwoCol ? 24 : 16,
                      12,
                      isTwoCol ? 24 : 16,
                      32,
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
                                    Icons.badge_outlined,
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
                                              ? 'Patient registration number (immutable)'
                                              : 'Auto-assigned patient number (offline safe)',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          idBannerLabel,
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
                            _SectionCard(
                              title: 'Identification',
                              subtitle:
                                  'Only full name is required — incomplete registration is supported.',
                              children: <Widget>[
                                TextFormField(
                                  controller: _fullNameCtrl,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: const InputDecoration(
                                    labelText: 'Full name *',
                                    hintText: 'e.g. Rajesh Kumar',
                                  ),
                                  validator: (String? value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Enter patient full name';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                                _ResponsivePair(
                                  isTwoCol: isTwoCol,
                                  first: _DatePickerField(
                                    label: 'Date of birth',
                                    valueText:
                                        _dateOfBirth == null
                                            ? null
                                            : dateFmt.format(_dateOfBirth!),
                                    trailingBadge: ageLabel,
                                    onTap: _pickDob,
                                    onClear:
                                        _dateOfBirth == null
                                            ? null
                                            : () => setState(
                                              () => _dateOfBirth = null,
                                            ),
                                  ),
                                  second: DropdownButtonFormField<String?>(
                                    initialValue: _sex,
                                    decoration: const InputDecoration(
                                      labelText: 'Sex (clinically relevant)',
                                    ),
                                    items: <DropdownMenuItem<String?>>[
                                      const DropdownMenuItem<String?>(
                                        value: null,
                                        child: Text('Not specified'),
                                      ),
                                      ...PatientSex.values.map(
                                        (PatientSex s) =>
                                            DropdownMenuItem<String?>(
                                              value: s.value,
                                              child: Text(s.label),
                                            ),
                                      ),
                                    ],
                                    onChanged:
                                        (String? v) => setState(() => _sex = v),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _SectionCard(
                              title: 'Contact details',
                              children: <Widget>[
                                _ResponsivePair(
                                  isTwoCol: isTwoCol,
                                  first: TextFormField(
                                    controller: _mobileCtrl,
                                    keyboardType: TextInputType.phone,
                                    decoration: const InputDecoration(
                                      labelText: 'Mobile number',
                                      prefixIcon: Icon(
                                        Icons.phone_outlined,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                  second: TextFormField(
                                    controller: _altPhoneCtrl,
                                    keyboardType: TextInputType.phone,
                                    decoration: const InputDecoration(
                                      labelText: 'Alternative number',
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                _ResponsivePair(
                                  isTwoCol: isTwoCol,
                                  first: TextFormField(
                                    controller: _emailCtrl,
                                    keyboardType: TextInputType.emailAddress,
                                    decoration: const InputDecoration(
                                      labelText: 'Email',
                                    ),
                                    validator: _validateOptionalEmail,
                                  ),
                                  second: TextFormField(
                                    controller: _emergencyCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Emergency contact',
                                      hintText: 'Name & phone',
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _addressCtrl,
                                  maxLines: 2,
                                  decoration: const InputDecoration(
                                    labelText: 'Address',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _SectionCard(
                              title: 'Clinical baseline',
                              children: <Widget>[
                                _ResponsivePair(
                                  isTwoCol: isTwoCol,
                                  first: TextFormField(
                                    controller: _heightCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Height (cm)',
                                    ),
                                    validator:
                                        (String? v) =>
                                            _validateOptionalPositiveNumber(
                                              v,
                                              'height in cm',
                                            ),
                                  ),
                                  second: TextFormField(
                                    controller: _weightCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Weight (kg)',
                                    ),
                                    validator:
                                        (String? v) =>
                                            _validateOptionalPositiveNumber(
                                              v,
                                              'weight in kg',
                                            ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                _ResponsivePair(
                                  isTwoCol: isTwoCol,
                                  first: DropdownButtonFormField<String?>(
                                    initialValue: _dominantHand,
                                    decoration: const InputDecoration(
                                      labelText: 'Dominant hand',
                                    ),
                                    items: <DropdownMenuItem<String?>>[
                                      const DropdownMenuItem<String?>(
                                        value: null,
                                        child: Text('Not specified'),
                                      ),
                                      ...DominantHand.values.map(
                                        (DominantHand h) =>
                                            DropdownMenuItem<String?>(
                                              value: h.value,
                                              child: Text(h.label),
                                            ),
                                      ),
                                    ],
                                    onChanged:
                                        (String? v) =>
                                            setState(() => _dominantHand = v),
                                  ),
                                  second: TextFormField(
                                    controller: _occupationCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Occupation',
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _allergiesCtrl,
                                  maxLines: 2,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Allergies & material sensitivities',
                                    hintText:
                                        'e.g. latex, silicone liner, adhesives',
                                    prefixIcon: Icon(
                                      Icons.warning_amber_rounded,
                                      size: 18,
                                      color: AppColors.statusDanger,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _medicalCtrl,
                                  maxLines: 2,
                                  decoration: const InputDecoration(
                                    labelText: 'Relevant medical history',
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _surgicalCtrl,
                                  maxLines: 2,
                                  decoration: const InputDecoration(
                                    labelText: 'Surgical history',
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _existingDevicesCtrl,
                                  maxLines: 2,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Existing prosthetic/orthotic devices',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _SectionCard(
                              title: 'Administrative & consents',
                              subtitle:
                                  'Data processing, photography, and AI consents are tracked separately.',
                              children: <Widget>[
                                _ResponsivePair(
                                  isTwoCol: isTwoCol,
                                  first: _DatePickerField(
                                    label: 'Registration date',
                                    valueText: dateFmt.format(
                                      _registrationDate,
                                    ),
                                    onTap:
                                        widget.isEditing
                                            ? null
                                            : _pickRegistrationDate,
                                  ),
                                  second: cliniciansAsync.when(
                                    loading:
                                        () => const InputDecorator(
                                          decoration: InputDecoration(
                                            labelText: 'Assigned clinician',
                                          ),
                                          child: Text('Loading...'),
                                        ),
                                    error:
                                        (_, __) => const InputDecorator(
                                          decoration: InputDecoration(
                                            labelText: 'Assigned clinician',
                                          ),
                                          child: Text('Local Clinician'),
                                        ),
                                    data: (List<Profile> clinicians) {
                                      final bool hasMatch = clinicians.any(
                                        (Profile p) =>
                                            p.id == _assignedClinicianId,
                                      );
                                      final String? safeValue =
                                          hasMatch
                                              ? _assignedClinicianId
                                              : null;
                                      return DropdownButtonFormField<String?>(
                                        initialValue: safeValue,
                                        decoration: const InputDecoration(
                                          labelText: 'Assigned clinician',
                                        ),
                                        items: <DropdownMenuItem<String?>>[
                                          const DropdownMenuItem<String?>(
                                            value: null,
                                            child: Text('Unassigned'),
                                          ),
                                          ...clinicians.map(
                                            (Profile p) =>
                                                DropdownMenuItem<String?>(
                                                  value: p.id,
                                                  child: Text(p.fullName),
                                                ),
                                          ),
                                        ],
                                        onChanged:
                                            (String? v) => setState(
                                              () => _assignedClinicianId = v,
                                            ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 14),
                                _ResponsivePair(
                                  isTwoCol: isTwoCol,
                                  first: TextFormField(
                                    controller: _refClinicianCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Referring clinician',
                                    ),
                                  ),
                                  second: TextFormField(
                                    controller: _refHospitalCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Referral hospital / centre',
                                    ),
                                  ),
                                ),
                                const Divider(height: 28),
                                SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  value: _dataConsent,
                                  onChanged:
                                      (bool v) =>
                                          setState(() => _dataConsent = v),
                                  title: const Text('Data processing consent'),
                                  subtitle: const Text(
                                    'Core clinical recordkeeping & offline storage.',
                                  ),
                                ),
                                SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  value: _photoConsent,
                                  onChanged:
                                      (bool v) =>
                                          setState(() => _photoConsent = v),
                                  title: const Text(
                                    'Clinical photography consent',
                                  ),
                                  subtitle: const Text(
                                    'Capture and annotation of clinical photographs.',
                                  ),
                                ),
                                SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  value: _aiConsent,
                                  onChanged:
                                      (bool v) =>
                                          setState(() => _aiConsent = v),
                                  title: const Text(
                                    'AI voice/text processing consent',
                                  ),
                                  subtitle: const Text(
                                    'Separate consent for AI-assisted history taking (Phase 10).',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      bottomNavigationBar:
          _isLoadingInitial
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
                                          context.go(
                                            '/patients/${widget.patientId}',
                                          );
                                        } else {
                                          context.go('/patients');
                                        }
                                      },
                              child: const Text('Cancel'),
                            ),
                            const SizedBox(width: 12),
                            FilledButton.icon(
                              onPressed: _isSaving ? null : _save,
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
                                    : 'Save patient',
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
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    this.subtitle,
    required this.children,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ClinicalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: theme.textTheme.titleMedium),
          if (subtitle != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(subtitle!, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _ResponsivePair extends StatelessWidget {
  const _ResponsivePair({
    required this.isTwoCol,
    required this.first,
    required this.second,
  });

  final bool isTwoCol;
  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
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

class _DatePickerField extends StatelessWidget {
  const _DatePickerField({
    required this.label,
    required this.valueText,
    this.trailingBadge,
    this.onTap,
    this.onClear,
  });

  final String label;
  final String? valueText;
  final String? trailingBadge;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon:
              onClear != null
                  ? IconButton(
                    tooltip: 'Clear date',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: onClear,
                  )
                  : const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                valueText ?? 'Select date',
                style:
                    valueText == null
                        ? theme.textTheme.bodyMedium
                        : theme.textTheme.bodyLarge,
              ),
            ),
            if (trailingBadge != null) ...<Widget>[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  trailingBadge!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
