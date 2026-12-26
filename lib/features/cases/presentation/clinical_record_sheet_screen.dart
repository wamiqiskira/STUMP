import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/utilities/unit_converter.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../database/database.dart';
import '../../../database/database_provider.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import '../../anatomy/domain/anatomy_models.dart';
import '../../clinical_assessment/domain/clinical_doc_models.dart';
import '../../clinical_assessment/presentation/inline_examination_card.dart';
import '../../measurements/domain/anatomical_diagram_models.dart';
import '../../measurements/domain/measurement_models.dart';
import '../../measurements/presentation/clinical_sketchpad_widget.dart';
import '../../measurements/presentation/interactive_measurement_diagrams.dart';
import '../../patients/domain/patient_form_data.dart';
import '../../photography/presentation/media_providers.dart';
import '../domain/case_form_data.dart';

/// Pending diagram value buffered before/during atomic unified save.
class _PendingDiagramEntry {
  const _PendingDiagramEntry({
    required this.name,
    required this.type,
    required this.method,
    required this.side,
    required this.unit,
    required this.numericValue,
  });

  final String name;
  final MeasurementType type;
  final MeasurementMethod method;
  final String side;
  final String unit;
  final double? numericValue;
}

/// Unified single-page dynamic clinical record combining Patient + Device +
/// Anatomical 1-inch Diagrams + Clinic Sketchpad + Notes + Photos + Fabrication + PDF.
class ClinicalRecordSheetScreen extends ConsumerStatefulWidget {
  const ClinicalRecordSheetScreen({super.key, this.caseId});

  /// Null for creating a brand-new unified record (`/records/new`).
  final String? caseId;

  @override
  ConsumerState<ClinicalRecordSheetScreen> createState() =>
      _ClinicalRecordSheetScreenState();
}

class _ClinicalRecordSheetScreenState
    extends ConsumerState<ClinicalRecordSheetScreen> {
  final ScrollController _scrollCtrl = ScrollController();

  // Section anchor keys for sticky jump-chip navigation
  final GlobalKey _kPatient = GlobalKey();
  final GlobalKey _kDiagrams = GlobalKey();
  final GlobalKey _kExam = GlobalKey();
  final GlobalKey _kSketch = GlobalKey();
  final GlobalKey _kNotes = GlobalKey();
  final GlobalKey _kHistory = GlobalKey();
  final GlobalKey _kPhotos = GlobalKey();
  final GlobalKey _kFab = GlobalKey();

  // Patient fields
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _allergyCtrl = TextEditingController();
  final TextEditingController _heightCtrl = TextEditingController();
  final TextEditingController _weightCtrl = TextEditingController();
  final TextEditingController _diagnosisCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  final TextEditingController _complaintCtrl = TextEditingController();
  final TextEditingController _hpiCtrl = TextEditingController();
  final TextEditingController _pmhCtrl = TextEditingController();
  final TextEditingController _poHistCtrl = TextEditingController();
  final TextEditingController _goalsCtrl = TextEditingController();
  DateTime? _dob;
  PatientSex? _sex;
  bool _consentData = true;
  bool _consentPhoto = false;
  bool _consentAi = false;
  bool _examExpanded = true;
  bool _examDirty = false;
  String? _generalAssessmentId;
  String? _domainAssessmentId;
  String? _historyId;
  final Map<String, String> _generalExamFindings = <String, String>{};
  final Map<String, String> _domainExamFindings = <String, String>{};
  String? _existingPatientId;
  Patient? _loadedPatient;
  Case? _loadedCase;

  // Case fields
  String _domain = 'prosthetics';
  String _region = 'lower_limb';
  String? _deviceId;
  String _laterality = 'right';
  CaseStatus _status = CaseStatus.assessment;
  DiagramFamily _diagramFamily = DiagramFamily.bkProsthetic;

  // Runtime state
  bool _loading = true;
  bool _saving = false;
  String? _activeCaseId;
  String? _jobNumber;
  String? _patientNumber;
  final Map<String, double> _diagramValuesMm = <String, double>{};
  final Map<String, _PendingDiagramEntry> _dirtyEntries =
      <String, _PendingDiagramEntry>{};
  final Map<String, String> _existingMeasurementIds = <String, String>{};
  ClinicalSketchDoc _sketchDoc = const ClinicalSketchDoc(
    template: SketchBackgroundTemplate.bkLimb,
    strokes: <SketchStroke>[],
  );
  List<Patient> _allPatients = const <Patient>[];
  List<Device> _allDevices = const <Device>[];
  Map<String, DeviceCategory> _categoriesById =
      const <String, DeviceCategory>{};
  List<ClinicalNote> _notes = const <ClinicalNote>[];

  @override
  void initState() {
    super.initState();
    _activeCaseId = widget.caseId;
    unawaited(_loadInitial());
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _allergyCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _diagnosisCtrl.dispose();
    _noteCtrl.dispose();
    _complaintCtrl.dispose();
    _hpiCtrl.dispose();
    _pmhCtrl.dispose();
    _poHistCtrl.dispose();
    _goalsCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    final db = ref.read(appDatabaseProvider);
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
    await db.measurementsDao.ensureStarterTemplatesSeeded();

    final List<Patient> pats =
        await (db.select(db.patients)
          ..where((t) => t.deletedAt.isNull())).get();
    final List<Device> devs =
        await (db.select(db.devices)..where((t) => t.deletedAt.isNull())).get();
    final List<DeviceCategory> cats =
        await (db.select(db.deviceCategories)
          ..where((t) => t.deletedAt.isNull())).get();
    final Map<String, DeviceCategory> catMap = <String, DeviceCategory>{
      for (final DeviceCategory cat in cats) cat.id: cat,
    };

    if (_activeCaseId != null) {
      final Case? c = await db.casesDao.getCaseById(_activeCaseId!);
      if (c != null) {
        final Patient? p = await db.patientsDao.getPatientById(c.patientId);
        final consents = await db.patientsDao.getPatientConsents(c.patientId);
        final meas =
            await (db.select(db.measurements)
              ..where((t) => t.caseId.equals(c.id))).get();
        final notes =
            await (db.select(db.clinicalNotes)
              ..where((t) => t.caseId.equals(c.id))).get();
        final histories =
            await (db.select(db.clinicalHistories)
              ..where((t) => t.caseId.equals(c.id))).get();
        final sketches =
            await (db.select(db.anatomicalAnnotations)
              ..where((t) => t.caseId.equals(c.id))).get();

        _loadedPatient = p;
        _loadedCase = c;
        _existingPatientId = p?.id;
        _patientNumber = p?.patientNumber;
        _jobNumber = c.jobNumber;
        _nameCtrl.text = p?.fullName ?? '';
        _phoneCtrl.text = p?.mobileNumber ?? '';
        _allergyCtrl.text = p?.allergies ?? '';
        _dob = p?.dateOfBirth;
        _heightCtrl.text =
            p?.heightCm == null ? '' : p!.heightCm!.toStringAsFixed(1);
        _weightCtrl.text =
            p?.weightKg == null ? '' : p!.weightKg!.toStringAsFixed(1);
        _sex = PatientSex.fromValue(p?.sex);
        for (final PatientConsent cn in consents) {
          if (cn.consentType == ConsentType.dataProcessing.value) {
            _consentData = cn.granted && cn.revokedAt == null;
          } else if (cn.consentType == ConsentType.photography.value) {
            _consentPhoto = cn.granted && cn.revokedAt == null;
          } else if (cn.consentType == ConsentType.aiProcessing.value) {
            _consentAi = cn.granted && cn.revokedAt == null;
          }
        }
        _domain = c.domain;
        _region = c.anatomicalRegion;
        _deviceId = c.deviceId;
        _laterality = c.laterality;
        _status = CaseStatus.fromValue(c.status);
        _diagnosisCtrl.text = c.diagnosis ?? '';
        _diagramFamily = DiagramFamily.fromCase(
          domain: c.domain,
          anatomicalRegion: c.anatomicalRegion,
          deviceName: c.deviceNameSnapshot,
        );

        for (final Measurement m in meas) {
          if (m.deletedAt != null) continue;
          final String k =
              '${m.laterality.toLowerCase()}::${m.measurementName}';
          _existingMeasurementIds[k] = m.id;
          if (m.numericValue != null) {
            _diagramValuesMm[k] = UnitConverter.convert(
              value: m.numericValue!,
              fromUnit: m.canonicalUnit,
              toUnit: 'mm',
            );
          }
        }

        _notes = notes.where((n) => n.deletedAt == null).toList();
        final assessments =
            await (db.select(db.clinicalAssessments)
              ..where((t) => t.caseId.equals(c.id))).get();
        for (final ClinicalAssessment a in assessments) {
          if (a.deletedAt != null) continue;
          final Map<String, String> decoded = _decodeDesignAttributes(
            a.findingsJson,
          );
          if (a.assessmentType == 'general') {
            _generalAssessmentId = a.id;
            _generalExamFindings
              ..clear()
              ..addAll(decoded);
          } else if (a.assessmentType ==
              (c.domain == 'orthotics' ? 'orthotic' : 'prosthetic')) {
            _domainAssessmentId = a.id;
            _domainExamFindings
              ..clear()
              ..addAll(decoded);
          }
        }
        if (histories.isNotEmpty) {
          final ClinicalHistory latestHist = histories.last;
          _historyId = latestHist.id;
          final Map<String, String> hMap = _decodeDesignAttributes(
            latestHist.structuredJson,
          );
          _complaintCtrl.text = hMap['chief_complaint'] ?? '';
          _hpiCtrl.text = hMap['history_of_present_illness'] ?? '';
          _pmhCtrl.text = hMap['past_medical_history'] ?? '';
          _poHistCtrl.text = hMap['po_history'] ?? '';
          _goalsCtrl.text = hMap['patient_goals'] ?? '';
        }
        for (final AnatomicalAnnotation a in sketches.reversed) {
          if (a.annotationType == 'clinical_sketch' && a.deletedAt == null) {
            _sketchDoc = ClinicalSketchDoc.fromJsonString(a.geometryJson);
            break;
          }
        }
      }
    } else {
      // Pre-select BK prosthesis so the default anatomical BK sheet shows right away!
      for (final Device d in devs) {
        if (d.id == 'dev-pros-ll-bk') {
          _deviceId = d.id;
          break;
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _allPatients = pats;
      _allDevices = devs;
      _categoriesById = catMap;
      _loading = false;
    });
  }

  void _jumpTo(GlobalKey key) {
    final BuildContext? ctx = key.currentContext;
    if (ctx == null) return;
    unawaited(
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _onDiagramValueChanged({
    required String measurementName,
    required MeasurementType measurementType,
    required MeasurementMethod measurementMethod,
    required String side,
    required String unit,
    required double? numericValue,
  }) {
    final String k = '${side.toLowerCase()}::$measurementName';
    setState(() {
      if (numericValue != null) {
        _diagramValuesMm[k] = UnitConverter.convert(
          value: numericValue,
          fromUnit: unit,
          toUnit: 'mm',
        );
      } else {
        _diagramValuesMm.remove(k);
      }
      _dirtyEntries[k] = _PendingDiagramEntry(
        name: measurementName,
        type: measurementType,
        method: measurementMethod,
        side: side,
        unit: unit,
        numericValue: numericValue,
      );
    });
  }

  Map<String, String> _decodeDesignAttributes(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) {
      return const <String, String>{};
    }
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
      // Preserve safe empty fallback if malformed JSON.
    }
    return const <String, String>{};
  }

  Future<String?> _saveRecord({bool silent = false}) async {
    if (_saving) return _activeCaseId;
    final String patientName = _nameCtrl.text.trim();
    if (patientName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a patient name to save record.')),
      );
      _jumpTo(_kPatient);
      return null;
    }

    setState(() => _saving = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final double? parsedHeight = double.tryParse(_heightCtrl.text.trim());
      final double? parsedWeight = double.tryParse(_weightCtrl.text.trim());
      final Patient? basePat = _loadedPatient;
      final PatientFormData patData = PatientFormData(
        fullName: patientName,
        dateOfBirth: _dob ?? basePat?.dateOfBirth,
        mobileNumber: _phoneCtrl.text.trim(),
        altPhone: basePat?.altPhone,
        email: basePat?.email,
        address: basePat?.address,
        emergencyContact: basePat?.emergencyContact,
        heightCm: parsedHeight ?? basePat?.heightCm,
        weightKg: parsedWeight ?? basePat?.weightKg,
        dominantHand: basePat?.dominantHand,
        occupation: basePat?.occupation,
        medicalHistory: basePat?.medicalHistory,
        surgicalHistory: basePat?.surgicalHistory,
        existingDevices: basePat?.existingDevices,
        allergies: _allergyCtrl.text.trim(),
        sex: _sex?.value,
        referringClinician: basePat?.referringClinician,
        referralHospital: basePat?.referralHospital,
        assignedClinicianId: basePat?.assignedClinicianId,
        dataProcessingConsent: _consentData,
        photographyConsent: _consentPhoto,
        aiProcessingConsent: _consentAi,
      );

      String patientId;
      if (_existingPatientId != null) {
        patientId = _existingPatientId!;
        final Patient updated = await db.patientsDao.updatePatientAtomic(
          patientId: patientId,
          data: patData,
        );
        _loadedPatient = updated;
      } else {
        final Patient created = await db.patientsDao.createPatientAtomic(
          patData,
        );
        patientId = created.id;
        _existingPatientId = created.id;
        _patientNumber = created.patientNumber;
        _loadedPatient = created;
      }

      String? devSnapshot;
      for (final Device d in _allDevices) {
        if (d.id == _deviceId) {
          devSnapshot = d.name;
          break;
        }
      }

      final Case? baseCase = _loadedCase;
      final CaseFormData caseData = CaseFormData(
        patientId: patientId,
        domain: _domain,
        anatomicalRegion: _region,
        deviceId: _deviceId,
        deviceNameSnapshot: devSnapshot ?? baseCase?.deviceNameSnapshot,
        designAttributes: _decodeDesignAttributes(baseCase?.designJson),
        laterality: _laterality,
        diagnosis: _diagnosisCtrl.text.trim(),
        referralInfo: baseCase?.referralInfo,
        clinicianId: baseCase?.clinicianId,
        technicianId: baseCase?.technicianId,
        priority: baseCase?.priority ?? CasePriority.routine.value,
        notes: baseCase?.notes,
      );

      String caseId;
      if (_activeCaseId != null) {
        caseId = _activeCaseId!;
        final Case existing = await db.casesDao.updateCaseAtomic(
          caseId: caseId,
          data: caseData,
        );
        _loadedCase = existing;
        if (existing.status != _status.value) {
          _loadedCase = await db.casesDao.transitionCaseStatus(
            caseId: caseId,
            newStatus: _status,
          );
        }
      } else {
        final Case createdCase = await db.casesDao.createCaseAtomic(caseData);
        caseId = createdCase.id;
        _activeCaseId = createdCase.id;
        _jobNumber = createdCase.jobNumber;
        _loadedCase = createdCase;
        if (_status != CaseStatus.registered) {
          _loadedCase = await db.casesDao.transitionCaseStatus(
            caseId: caseId,
            newStatus: _status,
          );
        }
      }

      // Persist every entered anatomical diagram measurement losslessly (canonical mm).
      final List<MapEntry<String, _PendingDiagramEntry>> pending =
          _dirtyEntries.entries.toList();
      for (final MapEntry<String, _PendingDiagramEntry> item in pending) {
        final _PendingDiagramEntry e = item.value;
        if (e.numericValue == null &&
            !_existingMeasurementIds.containsKey(item.key)) {
          continue;
        }
        final Measurement saved = await db.measurementsDao
            .saveMeasurementAtomic(
              MeasurementEntryInput(
                existingMeasurementId: _existingMeasurementIds[item.key],
                patientId: patientId,
                caseId: caseId,
                measurementName: e.name,
                measurementType: e.type.value,
                numericValueDisplay: e.numericValue,
                canonicalUnit: 'mm',
                displayUnit: e.unit,
                laterality: e.side,
                anatomicalRegion: _region,
                measurementTechnique: e.method.label,
                correctionReason: 'Updated via diagram sheet',
              ),
            );
        _existingMeasurementIds[item.key] = saved.id;
      }
      _dirtyEntries.clear();

      // Persist quick note if entered.
      if (_noteCtrl.text.trim().isNotEmpty) {
        final ClinicalNote added = await db.clinicalDocsDao.saveNoteAtomic(
          ClinicalNoteInput(
            caseId: caseId,
            body: _noteCtrl.text.trim(),
            noteType: 'general',
          ),
        );
        _notes = <ClinicalNote>[added, ..._notes];
        _noteCtrl.clear();
      }

      // Persist inline clinical examination dropdowns (general + prosthetic/orthotic).
      if (_examDirty || _generalExamFindings.isNotEmpty) {
        final Map<String, String> cleanGeneral = <String, String>{
          for (final MapEntry<String, String> e in _generalExamFindings.entries)
            if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
        };
        if (cleanGeneral.isNotEmpty || _generalAssessmentId != null) {
          final ClinicalAssessment savedGen = await db.clinicalDocsDao
              .saveAssessmentAtomic(
                AssessmentInput(
                  existingAssessmentId: _generalAssessmentId,
                  caseId: caseId,
                  assessmentType: 'general',
                  findings: cleanGeneral,
                ),
              );
          _generalAssessmentId = savedGen.id;
        }
      }
      if (_examDirty || _domainExamFindings.isNotEmpty) {
        final Map<String, String> cleanDom = <String, String>{
          for (final MapEntry<String, String> e in _domainExamFindings.entries)
            if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
        };
        if (cleanDom.isNotEmpty || _domainAssessmentId != null) {
          final ClinicalAssessment savedDom = await db.clinicalDocsDao
              .saveAssessmentAtomic(
                AssessmentInput(
                  existingAssessmentId: _domainAssessmentId,
                  caseId: caseId,
                  assessmentType:
                      _domain == 'orthotics' ? 'orthotic' : 'prosthetic',
                  findings: cleanDom,
                ),
              );
          _domainAssessmentId = savedDom.id;
        }
      }
      _examDirty = false;

      // Persist inline clinical history fields if entered.
      final Map<String, String> histFields = <String, String>{
        if (_complaintCtrl.text.trim().isNotEmpty)
          'chief_complaint': _complaintCtrl.text.trim(),
        if (_hpiCtrl.text.trim().isNotEmpty)
          'history_of_present_illness': _hpiCtrl.text.trim(),
        if (_pmhCtrl.text.trim().isNotEmpty)
          'past_medical_history': _pmhCtrl.text.trim(),
        if (_poHistCtrl.text.trim().isNotEmpty)
          'po_history': _poHistCtrl.text.trim(),
        if (_goalsCtrl.text.trim().isNotEmpty)
          'patient_goals': _goalsCtrl.text.trim(),
      };
      if (histFields.isNotEmpty) {
        final ClinicalHistory savedHist = await db.clinicalDocsDao
            .saveHistoryAtomic(
              HistoryInput(
                existingHistoryId: _historyId,
                patientId: patientId,
                caseId: caseId,
                fields: histFields,
              ),
            );
        _historyId = savedHist.id;
      }

      if (!mounted) return caseId;
      if (!silent) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved complete record ${_jobNumber ?? ''} offline.'),
          ),
        );
      }
      setState(() {});
      return caseId;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveSketch(ClinicalSketchDoc doc) async {
    setState(() => _sketchDoc = doc);
    final String? caseId = await _saveRecord(silent: true);
    if (caseId == null || !mounted) return;
    final AnatomicalAnnotation created = await ref
        .read(appDatabaseProvider)
        .anatomyDao
        .createAnnotationAtomic(
          caseId: caseId,
          modelId:
              _diagramFamily == DiagramFamily.upperLimbProsthetic
                  ? 'upper_limb'
                  : _diagramFamily == DiagramFamily.spinalOrthotic
                  ? 'spine'
                  : 'lower_limb',
          annotationType: 'clinical_sketch',
          geometry: const AnatomyAnnotationGeometry(
            points: <Vec3>[Vec3(0, 0, 0)],
          ),
          notes: 'Clinic paper sketch (${doc.totalMarkCount} marks)',
        );
    // Keep full sketch JSON cleanly inside geometryJson for exact reload.
    final db = ref.read(appDatabaseProvider);
    await (db.update(db.anatomicalAnnotations)
      ..where((t) => t.id.equals(created.id))).write(
      AnatomicalAnnotationsCompanion(
        geometryJson: Value<String>(doc.toJsonString()),
      ),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clinic sketch saved offline.')),
      );
    }
  }

  Future<void> _openModule(String subRoute) async {
    final String? id = _activeCaseId ?? await _saveRecord(silent: true);
    if (id == null || !mounted) return;
    context.go('/cases/$id/$subRoute');
  }

  Future<bool> _confirmLeaveIfDirty() async {
    if (_dirtyEntries.isEmpty) return true;
    final String? choice = await showDialog<String>(
      context: context,
      builder:
          (BuildContext ctx) => AlertDialog(
            title: const Text('Unsaved diagram values'),
            content: Text(
              'You have ${_dirtyEntries.length} unsaved measurement(s). '
              'Save them offline before leaving?',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop('cancel'),
                child: const Text('Keep editing'),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop('discard'),
                child: const Text('Discard'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop('save'),
                child: const Text('Save & leave'),
              ),
            ],
          ),
    );
    if (choice == 'save') {
      final String? savedId = await _saveRecord();
      return savedId != null;
    }
    return choice == 'discard';
  }

  Future<void> _showMeasurementHistory(String measurementKey) async {
    final String? measId = _existingMeasurementIds[measurementKey];
    if (measId == null || !mounted) return;
    final List<MeasurementRevision> revs =
        await ref
            .read(appDatabaseProvider)
            .measurementsDao
            .watchMeasurementRevisions(measId)
            .first;
    if (!mounted) return;
    final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm');
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder:
          (BuildContext ctx) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Revision history',
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  if (revs.isEmpty)
                    const Text('Initial value recorded (no edits yet).')
                  else
                    ...revs.map(
                      (MeasurementRevision r) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '${r.previousNumericValue ?? r.previousTextValue ?? '-'} -> '
                          '${r.newNumericValue ?? r.newTextValue ?? '-'} ${r.unit} '
                          '(${fmt.format(r.changedAt.toLocal())})'
                          '${r.reason != null && r.reason!.isNotEmpty ? ' • ${r.reason}' : ''}',
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isWide = MediaQuery.sizeOf(context).width >= 900;

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Clinical record')),
        body: const ClinicalLoadingState(
          label: 'Loading unified clinical sheet...',
        ),
      );
    }

    final List<Device> filteredDevices =
        _allDevices.where((Device d) {
          final DeviceCategory? cat = _categoriesById[d.categoryId];
          final String devDomain = cat?.domain ?? _domain;
          return devDomain == _domain ||
              (_deviceId != null && d.id == _deviceId);
        }).toList();
    final List<Photograph> photos =
        _activeCaseId == null
            ? const <Photograph>[]
            : (ref.watch(casePhotosProvider(_activeCaseId!)).valueOrNull ??
                const <Photograph>[]);
    final DateFormat fmt = DateFormat('d MMM, HH:mm');

    return PopScope<Object?>(
      canPop: _dirtyEntries.isEmpty,
      onPopInvokedWithResult: (bool didPop, Object? _) async {
        if (didPop) return;
        final bool leave = await _confirmLeaveIfDirty();
        if (leave && context.mounted) {
          context.go('/dashboard');
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _nameCtrl.text.trim().isEmpty
                    ? 'New clinical record'
                    : _nameCtrl.text.trim(),
                style: theme.textTheme.titleLarge,
              ),
              Text(
                _jobNumber != null
                    ? '$_jobNumber • ${_patientNumber ?? ''}'
                    : 'Single-page patient, diagram & case sheet',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ],
          ),
          leading: IconButton(
            tooltip: 'Back to home',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () async {
              final bool leave = await _confirmLeaveIfDirty();
              if (leave && context.mounted) {
                context.go('/dashboard');
              }
            },
          ),
          actions: <Widget>[
            IconButton(
              tooltip: 'Export PDF',
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () => unawaited(_openModule('reports')),
            ),
            IconButton(
              tooltip: '3D Anatomy Studio',
              icon: const Icon(Icons.accessibility_new_rounded),
              onPressed: () => unawaited(_openModule('anatomy')),
            ),
          ],
        ),
        body: Column(
          children: <Widget>[
            // Sticky jump chips matching long paper-sheet sections
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(
                  bottom: BorderSide(color: theme.colorScheme.outline),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    _JumpChip('Patient & device', () => _jumpTo(_kPatient)),
                    _JumpChip(
                      'Diagrams (1" levels)',
                      () => _jumpTo(_kDiagrams),
                    ),
                    _JumpChip('Examination', () {
                      setState(() => _examExpanded = true);
                      _jumpTo(_kExam);
                    }),
                    _JumpChip('Sketchpad', () => _jumpTo(_kSketch)),
                    _JumpChip('Notes', () => _jumpTo(_kNotes)),
                    _JumpChip('History & ChatGPT', () => _jumpTo(_kHistory)),
                    _JumpChip(
                      'Photos (${photos.length})',
                      () => _jumpTo(_kPhotos),
                    ),
                    _JumpChip('Fabrication', () => _jumpTo(_kFab)),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollCtrl,
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 24 : 14,
                  vertical: 16,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1020),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        // SECTION 1 — Unified Patient & Device (never separated!)
                        KeyedSubtree(
                          key: _kPatient,
                          child: ClinicalCard(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Patient & device',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                if (_allPatients.isNotEmpty &&
                                    _activeCaseId == null) ...<Widget>[
                                  DropdownButtonFormField<String?>(
                                    isExpanded: true,
                                    initialValue: _existingPatientId,
                                    decoration: const InputDecoration(
                                      labelText:
                                          'Existing patient (leave blank for new)',
                                    ),
                                    items: <DropdownMenuItem<String?>>[
                                      const DropdownMenuItem<String?>(
                                        value: null,
                                        child: Text('+ New patient'),
                                      ),
                                      ..._allPatients.map(
                                        (
                                          Patient p,
                                        ) => DropdownMenuItem<String?>(
                                          value: p.id,
                                          child: Text(
                                            '${p.fullName} (${p.patientNumber})',
                                          ),
                                        ),
                                      ),
                                    ],
                                    onChanged: (String? id) {
                                      setState(() {
                                        _existingPatientId = id;
                                        if (id != null) {
                                          final Patient match = _allPatients
                                              .firstWhere((p) => p.id == id);
                                          _loadedPatient = match;
                                          _nameCtrl.text = match.fullName;
                                          _phoneCtrl.text =
                                              match.mobileNumber ?? '';
                                          _allergyCtrl.text =
                                              match.allergies ?? '';
                                          _dob = match.dateOfBirth;
                                          _heightCtrl.text =
                                              match.heightCm == null
                                                  ? ''
                                                  : match.heightCm!
                                                      .toStringAsFixed(1);
                                          _weightCtrl.text =
                                              match.weightKg == null
                                                  ? ''
                                                  : match.weightKg!
                                                      .toStringAsFixed(1);
                                          _sex = PatientSex.fromValue(
                                            match.sex,
                                          );
                                        } else {
                                          _loadedPatient = null;
                                          _dob = null;
                                          _nameCtrl.clear();
                                          _phoneCtrl.clear();
                                          _allergyCtrl.clear();
                                          _heightCtrl.clear();
                                          _weightCtrl.clear();
                                        }
                                      });
                                    },
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                _responsiveFields(
                                  isWide: isWide,
                                  children: <({int flex, Widget child})>[
                                    (
                                      flex: 4,
                                      child: TextField(
                                        controller: _nameCtrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Patient full name *',
                                          hintText: 'e.g. Rajesh Kumar',
                                        ),
                                      ),
                                    ),
                                    (
                                      flex: 3,
                                      child: TextField(
                                        controller: _phoneCtrl,
                                        keyboardType: TextInputType.phone,
                                        decoration: const InputDecoration(
                                          labelText: 'Mobile number',
                                        ),
                                      ),
                                    ),
                                    (
                                      flex: 2,
                                      child:
                                          DropdownButtonFormField<PatientSex>(
                                            isExpanded: true,
                                            initialValue: _sex,
                                            decoration: const InputDecoration(
                                              labelText: 'Sex',
                                            ),
                                            items:
                                                PatientSex.values
                                                    .map(
                                                      (PatientSex s) =>
                                                          DropdownMenuItem(
                                                            value: s,
                                                            child: Text(
                                                              s.label,
                                                            ),
                                                          ),
                                                    )
                                                    .toList(),
                                            onChanged:
                                                (PatientSex? v) =>
                                                    setState(() => _sex = v),
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: <Widget>[
                                    SegmentedButton<String>(
                                      segments: const <ButtonSegment<String>>[
                                        ButtonSegment(
                                          value: 'prosthetics',
                                          label: Text('Prosthetics'),
                                        ),
                                        ButtonSegment(
                                          value: 'orthotics',
                                          label: Text('Orthotics'),
                                        ),
                                      ],
                                      selected: <String>{_domain},
                                      onSelectionChanged: (Set<String> s) {
                                        setState(() {
                                          _domain = s.first;
                                          _diagramFamily =
                                              DiagramFamily.fromCase(
                                                domain: _domain,
                                                anatomicalRegion: _region,
                                              );
                                        });
                                      },
                                    ),
                                    SegmentedButton<String>(
                                      segments: const <ButtonSegment<String>>[
                                        ButtonSegment(
                                          value: 'right',
                                          label: Text('Right'),
                                        ),
                                        ButtonSegment(
                                          value: 'left',
                                          label: Text('Left'),
                                        ),
                                        ButtonSegment(
                                          value: 'bilateral',
                                          label: Text('Bilateral'),
                                        ),
                                      ],
                                      selected: <String>{_laterality},
                                      onSelectionChanged:
                                          (Set<String> s) => setState(
                                            () => _laterality = s.first,
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                _responsiveFields(
                                  isWide: isWide,
                                  children: <({int flex, Widget child})>[
                                    (
                                      flex: 4,
                                      child: DropdownButtonFormField<String?>(
                                        isExpanded: true,
                                        initialValue: _deviceId,
                                        decoration: const InputDecoration(
                                          labelText: 'Device type',
                                        ),
                                        items:
                                            filteredDevices
                                                .map(
                                                  (Device d) =>
                                                      DropdownMenuItem<String?>(
                                                        value: d.id,
                                                        child: Text(
                                                          d.name,
                                                          overflow:
                                                              TextOverflow
                                                                  .ellipsis,
                                                        ),
                                                      ),
                                                )
                                                .toList(),
                                        onChanged: (String? id) {
                                          setState(() {
                                            _deviceId = id;
                                            final Device? dev = filteredDevices
                                                .cast<Device?>()
                                                .firstWhere(
                                                  (d) => d?.id == id,
                                                  orElse: () => null,
                                                );
                                            if (dev != null) {
                                              final DeviceCategory? cat =
                                                  _categoriesById[dev
                                                      .categoryId];
                                              if (cat != null) {
                                                _region = cat.anatomicalRegion;
                                              }
                                            }
                                            _diagramFamily =
                                                DiagramFamily.fromCase(
                                                  domain: _domain,
                                                  anatomicalRegion: _region,
                                                  deviceName: dev?.name,
                                                );
                                          });
                                        },
                                      ),
                                    ),
                                    (
                                      flex: 2,
                                      child:
                                          DropdownButtonFormField<CaseStatus>(
                                            isExpanded: true,
                                            initialValue: _status,
                                            decoration: const InputDecoration(
                                              labelText: 'Stage / status',
                                            ),
                                            items:
                                                CaseStatus.values
                                                    .map(
                                                      (CaseStatus st) =>
                                                          DropdownMenuItem(
                                                            value: st,
                                                            child: Text(
                                                              st.label,
                                                            ),
                                                          ),
                                                    )
                                                    .toList(),
                                            onChanged: (CaseStatus? v) {
                                              if (v != null) {
                                                setState(() => _status = v);
                                              }
                                            },
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                _responsiveFields(
                                  isWide: isWide,
                                  children: <({int flex, Widget child})>[
                                    (
                                      flex: 3,
                                      child: TextField(
                                        controller: _diagnosisCtrl,
                                        decoration: const InputDecoration(
                                          labelText:
                                              'Clinical diagnosis / cause',
                                        ),
                                      ),
                                    ),
                                    (
                                      flex: 2,
                                      child: TextField(
                                        controller: _allergyCtrl,
                                        decoration: const InputDecoration(
                                          labelText:
                                              'Allergies / sensitivities',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  children: <Widget>[
                                    FilterChip(
                                      label: const Text('Data consent'),
                                      selected: _consentData,
                                      onSelected:
                                          (v) =>
                                              setState(() => _consentData = v),
                                    ),
                                    FilterChip(
                                      label: const Text('Photo consent'),
                                      selected: _consentPhoto,
                                      onSelected:
                                          (v) =>
                                              setState(() => _consentPhoto = v),
                                    ),
                                    FilterChip(
                                      label: const Text('AI consent'),
                                      selected: _consentAi,
                                      onSelected:
                                          (v) => setState(() => _consentAi = v),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  childrenPadding: const EdgeInsets.only(
                                    top: 6,
                                  ),
                                  title: Text(
                                    'More patient details (DOB, height, weight)',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  children: <Widget>[
                                    _responsiveFields(
                                      isWide: isWide,
                                      children: <({int flex, Widget child})>[
                                        (
                                          flex: 2,
                                          child: OutlinedButton.icon(
                                            onPressed: () async {
                                              final DateTime now =
                                                  DateTime.now();
                                              final DateTime? picked =
                                                  await showDatePicker(
                                                    context: context,
                                                    initialDate:
                                                        _dob ??
                                                        DateTime(
                                                          now.year - 35,
                                                          1,
                                                          1,
                                                        ),
                                                    firstDate: DateTime(1900),
                                                    lastDate: now,
                                                  );
                                              if (picked != null && mounted) {
                                                setState(() => _dob = picked);
                                              }
                                            },
                                            icon: const Icon(
                                              Icons.cake_outlined,
                                              size: 16,
                                            ),
                                            label: Text(
                                              _dob == null
                                                  ? 'Pick date of birth'
                                                  : DateFormat(
                                                    'd MMM yyyy',
                                                  ).format(_dob!),
                                            ),
                                          ),
                                        ),
                                        (
                                          flex: 1,
                                          child: TextField(
                                            controller: _heightCtrl,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                  decimal: true,
                                                ),
                                            decoration: const InputDecoration(
                                              labelText: 'Height (cm)',
                                            ),
                                          ),
                                        ),
                                        (
                                          flex: 1,
                                          child: TextField(
                                            controller: _weightCtrl,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                  decimal: true,
                                                ),
                                            decoration: const InputDecoration(
                                              labelText: 'Weight (kg)',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // SECTION 2 — Interactive Anatomical Measurement Diagrams (1" levels)
                        KeyedSubtree(
                          key: _kDiagrams,
                          child: InteractiveMeasurementDiagrams(
                            family: _diagramFamily,
                            laterality: _laterality,
                            valuesByKey: _diagramValuesMm,
                            onFamilyChanged:
                                (DiagramFamily fam) =>
                                    setState(() => _diagramFamily = fam),
                            onValueChanged: _onDiagramValueChanged,
                          ),
                        ),
                        if (_diagramValuesMm.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 10),
                          ClinicalCard(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Recorded measurements (${_diagramValuesMm.length})',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children:
                                      _diagramValuesMm.entries.map((e) {
                                        final List<String> parts = e.key.split(
                                          '::',
                                        );
                                        final String sideTag =
                                            parts.isNotEmpty
                                                ? parts.first.toUpperCase()
                                                : '';
                                        final String label =
                                            parts.length > 1 ? parts[1] : e.key;
                                        final String inVal =
                                            UnitConverter.formatValue(
                                              UnitConverter.convert(
                                                value: e.value,
                                                fromUnit: 'mm',
                                                toUnit: 'in',
                                              ),
                                            );
                                        return ActionChip(
                                          visualDensity: VisualDensity.compact,
                                          onPressed:
                                              _existingMeasurementIds
                                                      .containsKey(e.key)
                                                  ? () => unawaited(
                                                    _showMeasurementHistory(
                                                      e.key,
                                                    ),
                                                  )
                                                  : null,
                                          label: Text(
                                            '$label ($sideTag): $inVal in',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  fontFeatures:
                                                      AppTypography
                                                          .tabularFigures,
                                                ),
                                          ),
                                        );
                                      }).toList(),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),

                        // Quick actions right inside the main measurements area
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: <Widget>[
                            FilledButton.tonalIcon(
                              onPressed: () {
                                setState(() => _examExpanded = true);
                                WidgetsBinding.instance.addPostFrameCallback(
                                  (_) => _jumpTo(_kExam),
                                );
                              },
                              icon: const Icon(
                                Icons.fact_check_outlined,
                                size: 18,
                              ),
                              label: const Text('Add examination'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () => _jumpTo(_kHistory),
                              icon: const Icon(
                                Icons.history_edu_outlined,
                                size: 18,
                              ),
                              label: const Text('Add clinical history'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // SECTION 2B — Inline Examination Dropdowns (General + Prosthetic/Orthotic)
                        KeyedSubtree(
                          key: _kExam,
                          child: InlineExaminationCard(
                            domain: _domain,
                            isWide: isWide,
                            expanded: _examExpanded,
                            onToggleExpanded:
                                () => setState(
                                  () => _examExpanded = !_examExpanded,
                                ),
                            generalFindings: _generalExamFindings,
                            domainFindings: _domainExamFindings,
                            onGeneralChanged: (String k, String? v) {
                              setState(() {
                                if (v == null || v.isEmpty) {
                                  _generalExamFindings.remove(k);
                                } else {
                                  _generalExamFindings[k] = v;
                                }
                                _examDirty = true;
                              });
                            },
                            onDomainChanged: (String k, String? v) {
                              setState(() {
                                if (v == null || v.isEmpty) {
                                  _domainExamFindings.remove(k);
                                } else {
                                  _domainExamFindings[k] = v;
                                }
                                _examDirty = true;
                              });
                            },
                            onOpenFullAssessment:
                                () => unawaited(_openModule('clinical')),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // SECTION 3 — Freehand Clinic Paper Sketchpad
                        KeyedSubtree(
                          key: _kSketch,
                          child: RepaintBoundary(
                            child: ClinicalSketchpadWidget(
                              initialDoc: _sketchDoc,
                              onSaveSketch:
                                  (ClinicalSketchDoc doc) =>
                                      unawaited(_saveSketch(doc)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // SECTION 4 — Clinical Notes
                        KeyedSubtree(
                          key: _kNotes,
                          child: ClinicalCard(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        'Assessment & clinical notes',
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed:
                                          () => unawaited(
                                            _openModule('clinical'),
                                          ),
                                      child: const Text('Full assessment'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                TextField(
                                  controller: _noteCtrl,
                                  maxLines: 3,
                                  decoration: const InputDecoration(
                                    labelText: 'Add a quick clinical note',
                                    hintText:
                                        'Skin condition, bony prominences, alignment, socket fit...',
                                  ),
                                ),
                                if (_notes.isNotEmpty) ...<Widget>[
                                  const Divider(height: 20),
                                  ..._notes
                                      .take(4)
                                      .map(
                                        (ClinicalNote n) => Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              const Icon(
                                                Icons.sticky_note_2_outlined,
                                                size: 16,
                                                color: AppColors.primaryLight,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  '${n.body}  (${fmt.format(n.createdAt.toLocal())})',
                                                  style:
                                                      theme.textTheme.bodySmall,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // SECTION 5 — History & Bring Your Own ChatGPT (SIWC)
                        KeyedSubtree(
                          key: _kHistory,
                          child: ClinicalCard(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Text(
                                  'Clinical history & ChatGPT (SIWC)',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextField(
                                  controller: _complaintCtrl,
                                  maxLines: 2,
                                  decoration: const InputDecoration(
                                    labelText: 'Chief complaint',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _responsiveFields(
                                  isWide: isWide,
                                  children: <({int flex, Widget child})>[
                                    (
                                      flex: 1,
                                      child: TextField(
                                        controller: _hpiCtrl,
                                        maxLines: 2,
                                        decoration: const InputDecoration(
                                          labelText:
                                              'History of present illness',
                                        ),
                                      ),
                                    ),
                                    (
                                      flex: 1,
                                      child: TextField(
                                        controller: _pmhCtrl,
                                        maxLines: 2,
                                        decoration: const InputDecoration(
                                          labelText: 'Past medical history',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                _responsiveFields(
                                  isWide: isWide,
                                  children: <({int flex, Widget child})>[
                                    (
                                      flex: 1,
                                      child: TextField(
                                        controller: _poHistCtrl,
                                        maxLines: 2,
                                        decoration: const InputDecoration(
                                          labelText:
                                              'Previous prosthesis / orthosis',
                                        ),
                                      ),
                                    ),
                                    (
                                      flex: 1,
                                      child: TextField(
                                        controller: _goalsCtrl,
                                        maxLines: 2,
                                        decoration: const InputDecoration(
                                          labelText: 'Patient goals',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: FilledButton.tonalIcon(
                                    onPressed:
                                        () => unawaited(
                                          _openModule('ai-interview'),
                                        ),
                                    icon: const Icon(
                                      Icons.mic_none_rounded,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'Continue with ChatGPT / AI Interview',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // SECTION 6 — Photos strip
                        KeyedSubtree(
                          key: _kPhotos,
                          child: ClinicalCard(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  alignment: WrapAlignment.spaceBetween,
                                  children: <Widget>[
                                    Text(
                                      'Clinical photos (${photos.length})',
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    FilledButton.tonalIcon(
                                      onPressed:
                                          () =>
                                              unawaited(_openModule('photos')),
                                      icon: const Icon(
                                        Icons.photo_camera_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Camera / annotate'),
                                    ),
                                  ],
                                ),
                                if (photos.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    height: 76,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: photos.length,
                                      separatorBuilder:
                                          (_, _) => const SizedBox(width: 8),
                                      itemBuilder: (
                                        BuildContext context,
                                        int i,
                                      ) {
                                        final Photograph p = photos[i];
                                        final File? f =
                                            p.localPath != null
                                                ? File(p.localPath!)
                                                : null;
                                        return ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          child: SizedBox(
                                            width: 76,
                                            child:
                                                f != null && f.existsSync()
                                                    ? Image.file(
                                                      f,
                                                      fit: BoxFit.cover,
                                                    )
                                                    : ColoredBox(
                                                      color:
                                                          theme
                                                              .colorScheme
                                                              .surfaceContainerHighest,
                                                      child: const Icon(
                                                        Icons.image_outlined,
                                                      ),
                                                    ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // SECTION 7 — Fabrication, Fitting & PDF Export
                        KeyedSubtree(
                          key: _kFab,
                          child: ClinicalCard(
                            padding: const EdgeInsets.all(16),
                            child: Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: <Widget>[
                                OutlinedButton.icon(
                                  onPressed:
                                      () =>
                                          unawaited(_openModule('fabrication')),
                                  icon: const Icon(
                                    Icons.build_outlined,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'Casting, scan, fitting & delivery',
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed:
                                      () => unawaited(_openModule('reports')),
                                  icon: const Icon(
                                    Icons.picture_as_pdf_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Export offline PDF'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(top: BorderSide(color: theme.colorScheme.outline)),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _dirtyEntries.isEmpty
                        ? 'All changes saved locally'
                        : '${_dirtyEntries.length} diagram value(s) ready to save',
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _saving ? null : () => unawaited(_saveRecord()),
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: Text(_saving ? 'Saving...' : 'Save record'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _responsiveFields({
    required bool isWide,
    required List<({int flex, Widget child})> children,
  }) {
    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 10),
            Expanded(flex: children[i].flex, child: children[i].child),
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < children.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 10),
          children[i].child,
        ],
      ],
    );
  }
}

class _JumpChip extends StatelessWidget {
  const _JumpChip(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ActionChip(
        label: Text(label),
        visualDensity: VisualDensity.compact,
        onPressed: onTap,
      ),
    );
  }
}
