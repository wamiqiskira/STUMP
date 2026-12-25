import 'dart:async' show unawaited;
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../database/daos/cases_dao.dart';
import '../../../database/database.dart';
import '../../../database/database_provider.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import '../../authentication/domain/auth_models.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../cases/presentation/case_providers.dart';
import 'fabrication_providers.dart';

/// Complete 6-tab fabrication & fitting lifecycle workspace (Part 15).
class FabricationWorkspaceScreen extends ConsumerWidget {
  const FabricationWorkspaceScreen({super.key, required this.caseId});

  final String caseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<CaseListItem?> caseAsync = ref.watch(
      caseByIdProvider(caseId),
    );

    return caseAsync.when(
      loading:
          () => Scaffold(
            appBar: AppBar(title: const Text('Fabrication & fitting')),
            body: const ClinicalLoadingState(label: 'Loading case...'),
          ),
      error:
          (Object e, _) => Scaffold(
            appBar: AppBar(title: const Text('Fabrication & fitting')),
            body: Center(child: Text('Error: $e')),
          ),
      data: (CaseListItem? caseItem) {
        if (caseItem == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Fabrication & fitting')),
            body: Center(
              child: ClinicalEmptyState(
                icon: Icons.build_outlined,
                title: 'Case not found',
                message: 'Return to cases to open the fabrication workflow.',
                actionLabel: 'Back to cases',
                onAction: () => context.go('/cases'),
              ),
            ),
          );
        }

        return DefaultTabController(
          length: 6,
          child: Scaffold(
            appBar: AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text('Fabrication & fitting'),
                  Text(
                    '${caseItem.patient.fullName} • ${caseItem.clinicalCase.jobNumber}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              leading: IconButton(
                tooltip: 'Back to case',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go('/cases/$caseId'),
              ),
              bottom: const TabBar(
                isScrollable: true,
                tabs: <Tab>[
                  Tab(text: 'Casting'),
                  Tab(text: 'Scanning'),
                  Tab(text: 'Design'),
                  Tab(text: 'Fabrication'),
                  Tab(text: 'Trial fitting'),
                  Tab(text: 'Delivery & follow-up'),
                ],
              ),
            ),
            body: TabBarView(
              children: <Widget>[
                _CastingTab(caseId: caseId),
                _ScanningTab(
                  caseId: caseId,
                  region: caseItem.clinicalCase.anatomicalRegion,
                ),
                _DesignTab(caseId: caseId),
                _FabricationTab(caseId: caseId),
                _FittingTab(caseId: caseId),
                _DeliveryFollowUpTab(
                  caseId: caseId,
                  patientId: caseItem.patient.id,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CastingTab extends ConsumerStatefulWidget {
  const _CastingTab({required this.caseId});
  final String caseId;

  @override
  ConsumerState<_CastingTab> createState() => _CastingTabState();
}

class _CastingTabState extends ConsumerState<_CastingTab> {
  final TextEditingController _methodCtrl = TextEditingController();
  final TextEditingController _posCtrl = TextEditingController();
  final TextEditingController _matCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  @override
  void dispose() {
    _methodCtrl.dispose();
    _posCtrl.dispose();
    _matCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ref
        .read(appDatabaseProvider)
        .fabricationDao
        .addCastingAtomic(
          caseId: widget.caseId,
          method: _methodCtrl.text,
          patientPosition: _posCtrl.text,
          materials: _matCtrl.text,
          notes: _notesCtrl.text,
        );
    _methodCtrl.clear();
    _posCtrl.clear();
    _matCtrl.clear();
    _notesCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Casting record saved offline.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final list =
        ref.watch(caseCastingsProvider(widget.caseId)).valueOrNull ??
        const <CastingRecord>[];
    final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm');
    return _StageScroll(
      form: ClinicalCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Record casting',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _methodCtrl,
              decoration: const InputDecoration(labelText: 'Casting method'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _posCtrl,
              decoration: const InputDecoration(labelText: 'Patient position'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _matCtrl,
              decoration: const InputDecoration(labelText: 'Materials'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Casting notes'),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => unawaited(_save()),
                child: const Text('Save casting'),
              ),
            ),
          ],
        ),
      ),
      history: list.map(
        (r) => ClinicalCard(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(r.method ?? 'Casting record'),
            subtitle: Text(
              '${fmt.format(r.castingDate.toLocal())}\n'
              'Pos: ${r.patientPosition ?? '—'} • Mat: ${r.materials ?? '—'}\n'
              '${r.notes ?? ''}',
            ),
          ),
        ),
      ),
    );
  }
}

class _ScanningTab extends ConsumerStatefulWidget {
  const _ScanningTab({required this.caseId, required this.region});
  final String caseId;
  final String region;

  @override
  ConsumerState<_ScanningTab> createState() => _ScanningTabState();
}

class _ScanningTabState extends ConsumerState<_ScanningTab> {
  final TextEditingController _scannerCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  String _format = 'stl';
  String? _pickedPath;
  int? _pickedSize;
  String? _pickedSha;

  @override
  void dispose() {
    _scannerCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final FilePickerResult? res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['stl', 'obj'],
    );
    if (res == null || res.files.single.path == null) return;
    final String path = res.files.single.path!;
    final File f = File(path);
    final List<int> bytes = await f.readAsBytes();
    final String ext = path.toLowerCase().endsWith('.obj') ? 'obj' : 'stl';
    if (!mounted) return;
    setState(() {
      _pickedPath = path;
      _pickedSize = bytes.length;
      _pickedSha = sha256.convert(bytes).toString();
      _format = ext;
    });
  }

  Future<void> _save() async {
    await ref
        .read(appDatabaseProvider)
        .fabricationDao
        .addScanAtomic(
          caseId: widget.caseId,
          fileFormat: _format,
          scannerInfo: _scannerCtrl.text,
          anatomicalRegion: widget.region,
          localPath: _pickedPath,
          fileSizeBytes: _pickedSize,
          sha256Checksum: _pickedSha,
          notes: _notesCtrl.text,
        );
    setState(() {
      _pickedPath = null;
      _pickedSize = null;
      _pickedSha = null;
    });
    _scannerCtrl.clear();
    _notesCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('3D scan metadata saved offline.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final list =
        ref.watch(caseScansProvider(widget.caseId)).valueOrNull ??
        const <ScanRecord>[];
    return _StageScroll(
      form: ClinicalCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Attach 3D scan (STL / OBJ)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Scans are indexed with size and SHA-256 checksum (no automatic heavy mesh rendering in v1).',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _format,
              decoration: const InputDecoration(labelText: 'File format'),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem(value: 'stl', child: Text('STL')),
                DropdownMenuItem(value: 'obj', child: Text('OBJ')),
              ],
              onChanged: (String? v) {
                if (v != null) setState(() => _format = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _scannerCtrl,
              decoration: const InputDecoration(labelText: 'Scanner info'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: () => unawaited(_pickFile()),
                  icon: const Icon(Icons.attach_file_rounded, size: 18),
                  label: Text(
                    _pickedPath == null
                        ? 'Select STL / OBJ file'
                        : 'File attached (${_pickedSize ?? 0} B)',
                  ),
                ),
                FilledButton(
                  onPressed: () => unawaited(_save()),
                  child: const Text('Save scan record'),
                ),
              ],
            ),
          ],
        ),
      ),
      history: list.map(
        (r) => ClinicalCard(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${r.fileFormat.toUpperCase()} • ${r.scannerInfo ?? 'Scanner'}',
            ),
            subtitle: Text(
              'Size: ${r.fileSizeBytes ?? 0} B • SHA: ${r.sha256Checksum?.substring(0, 10) ?? '—'}\n${r.notes ?? ''}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFeatures: AppTypography.tabularFigures,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesignTab extends ConsumerStatefulWidget {
  const _DesignTab({required this.caseId});
  final String caseId;

  @override
  ConsumerState<_DesignTab> createState() => _DesignTabState();
}

class _DesignTabState extends ConsumerState<_DesignTab> {
  final TextEditingController _designCtrl = TextEditingController();
  final TextEditingController _matCtrl = TextEditingController();
  final TextEditingController _suspCtrl = TextEditingController();
  final TextEditingController _alignCtrl = TextEditingController();
  final TextEditingController _rectCtrl = TextEditingController();

  @override
  void dispose() {
    _designCtrl.dispose();
    _matCtrl.dispose();
    _suspCtrl.dispose();
    _alignCtrl.dispose();
    _rectCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ref
        .read(appDatabaseProvider)
        .fabricationDao
        .addDesignAtomic(
          caseId: widget.caseId,
          deviceDesign: _designCtrl.text,
          material: _matCtrl.text,
          suspension: _suspCtrl.text,
          alignmentNotes: _alignCtrl.text,
          rectificationNotes: _rectCtrl.text,
        );
    _designCtrl.clear();
    _matCtrl.clear();
    _suspCtrl.clear();
    _alignCtrl.clear();
    _rectCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Design revision saved offline.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final list =
        ref.watch(caseDesignsProvider(widget.caseId)).valueOrNull ??
        const <DesignRecord>[];
    return _StageScroll(
      form: ClinicalCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'New design revision',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _designCtrl,
              decoration: const InputDecoration(
                labelText: 'Socket / orthosis design',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _matCtrl,
              decoration: const InputDecoration(labelText: 'Material'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _suspCtrl,
              decoration: const InputDecoration(labelText: 'Suspension'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _alignCtrl,
              decoration: const InputDecoration(labelText: 'Alignment notes'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _rectCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Rectification notes',
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => unawaited(_save()),
                child: const Text('Save design revision'),
              ),
            ),
          ],
        ),
      ),
      history: list.map(
        (r) => ClinicalCard(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Chip(label: Text('v${r.designVersion}')),
            title: Text(r.deviceDesign ?? 'Design revision'),
            subtitle: Text(
              'Material: ${r.material ?? '—'} • Suspension: ${r.suspension ?? '—'}\n'
              'Rectification: ${r.rectificationNotes ?? '—'}',
            ),
          ),
        ),
      ),
    );
  }
}

class _FabricationTab extends ConsumerStatefulWidget {
  const _FabricationTab({required this.caseId});
  final String caseId;

  @override
  ConsumerState<_FabricationTab> createState() => _FabricationTabState();
}

class _FabricationTabState extends ConsumerState<_FabricationTab> {
  final TextEditingController _matCtrl = TextEditingController();
  final TextEditingController _instCtrl = TextEditingController();
  final TextEditingController _remCtrl = TextEditingController();
  bool _qcTrim = false;
  bool _qcFinish = false;
  bool _qcHardware = false;
  bool _completed = false;

  @override
  void dispose() {
    _matCtrl.dispose();
    _instCtrl.dispose();
    _remCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ref
        .read(appDatabaseProvider)
        .fabricationDao
        .addFabricationAtomic(
          caseId: widget.caseId,
          materialsUsed: _matCtrl.text,
          instructions: _instCtrl.text,
          remarks: _remCtrl.text,
          qualityChecks: <String, bool>{
            'trimlines_checked': _qcTrim,
            'surface_finish': _qcFinish,
            'hardware_torque': _qcHardware,
          },
          markCompleted: _completed,
        );
    _matCtrl.clear();
    _instCtrl.clear();
    _remCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fabrication log saved offline.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final list =
        ref.watch(caseFabricationsProvider(widget.caseId)).valueOrNull ??
        const <FabricationRecord>[];
    return _StageScroll(
      form: ClinicalCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Fabrication entry',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _matCtrl,
              decoration: const InputDecoration(labelText: 'Materials used'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _instCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Fabrication instructions',
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('QC: Trimlines verified'),
              value: _qcTrim,
              onChanged: (v) => setState(() => _qcTrim = v ?? false),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('QC: Surface finish & edges'),
              value: _qcFinish,
              onChanged: (v) => setState(() => _qcFinish = v ?? false),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('QC: Hardware / fastener check'),
              value: _qcHardware,
              onChanged: (v) => setState(() => _qcHardware = v ?? false),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mark fabrication completed'),
              value: _completed,
              onChanged: (v) => setState(() => _completed = v),
            ),
            TextField(
              controller: _remCtrl,
              decoration: const InputDecoration(labelText: 'Remarks'),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => unawaited(_save()),
                child: const Text('Save fabrication record'),
              ),
            ),
          ],
        ),
      ),
      history: list.map(
        (r) => ClinicalCard(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              r.completedAt != null
                  ? 'Fabrication completed'
                  : 'Fabrication in progress',
            ),
            subtitle: Text(
              'Materials: ${r.materialsUsed ?? '—'}\n${r.remarks ?? ''}',
            ),
          ),
        ),
      ),
    );
  }
}

class _FittingTab extends ConsumerStatefulWidget {
  const _FittingTab({required this.caseId});
  final String caseId;

  @override
  ConsumerState<_FittingTab> createState() => _FittingTabState();
}

class _FittingTabState extends ConsumerState<_FittingTab> {
  final TextEditingController _alignCtrl = TextEditingController();
  final TextEditingController _pressureCtrl = TextEditingController();
  final TextEditingController _gaitCtrl = TextEditingController();
  final TextEditingController _feedbackCtrl = TextEditingController();
  final TextEditingController _modCtrl = TextEditingController();
  double _comfort = 7;
  bool _approve = false;

  @override
  void dispose() {
    _alignCtrl.dispose();
    _pressureCtrl.dispose();
    _gaitCtrl.dispose();
    _feedbackCtrl.dispose();
    _modCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ref
        .read(appDatabaseProvider)
        .fabricationDao
        .addFittingAtomic(
          caseId: widget.caseId,
          alignmentNotes: _alignCtrl.text,
          pressureAreas: _pressureCtrl.text,
          comfortScore: _comfort.round(),
          gaitObservations: _gaitCtrl.text,
          patientFeedback: _feedbackCtrl.text,
          modifications: _modCtrl.text,
          approve: _approve,
        );
    _alignCtrl.clear();
    _pressureCtrl.clear();
    _gaitCtrl.clear();
    _feedbackCtrl.clear();
    _modCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Trial fitting record saved offline.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthSession? session = ref.watch(authSessionProvider).valueOrNull;
    final bool canApprove = session?.canApproveClinicalRecords ?? true;
    final list =
        ref.watch(caseFittingsProvider(widget.caseId)).valueOrNull ??
        const <FittingRecord>[];
    return _StageScroll(
      form: ClinicalCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Trial fitting record',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text('Comfort score: ${_comfort.round()} / 10'),
            Slider(
              min: 1,
              max: 10,
              divisions: 9,
              value: _comfort,
              onChanged: (v) => setState(() => _comfort = v),
            ),
            TextField(
              controller: _alignCtrl,
              decoration: const InputDecoration(labelText: 'Alignment'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _pressureCtrl,
              decoration: const InputDecoration(labelText: 'Pressure areas'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _gaitCtrl,
              decoration: const InputDecoration(labelText: 'Gait observations'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _feedbackCtrl,
              decoration: const InputDecoration(labelText: 'Patient feedback'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _modCtrl,
              decoration: const InputDecoration(labelText: 'Modifications'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Clinician fitting approval'),
              value: _approve,
              onChanged:
                  canApprove ? (v) => setState(() => _approve = v) : null,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => unawaited(_save()),
                child: const Text('Save fitting record'),
              ),
            ),
          ],
        ),
      ),
      history: list.map(
        (r) => ClinicalCard(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              r.approvedAt != null
                  ? Icons.verified_rounded
                  : Icons.pending_outlined,
              color:
                  r.approvedAt != null
                      ? AppColors.statusSuccess
                      : AppColors.statusWarning,
            ),
            title: Text(
              'Comfort ${r.comfortScore ?? '—'}/10${r.approvedAt != null ? ' • Approved' : ''}',
            ),
            subtitle: Text(
              'Pressure: ${r.pressureAreas ?? '—'}\nGait: ${r.gaitObservations ?? '—'}',
            ),
          ),
        ),
      ),
    );
  }
}

class _DeliveryFollowUpTab extends ConsumerStatefulWidget {
  const _DeliveryFollowUpTab({required this.caseId, required this.patientId});
  final String caseId;
  final String patientId;

  @override
  ConsumerState<_DeliveryFollowUpTab> createState() =>
      _DeliveryFollowUpTabState();
}

class _DeliveryFollowUpTabState extends ConsumerState<_DeliveryFollowUpTab> {
  final TextEditingController _deviceCtrl = TextEditingController();
  final TextEditingController _eduCtrl = TextEditingController();
  final TextEditingController _wearCtrl = TextEditingController();
  final TextEditingController _maintCtrl = TextEditingController();
  final TextEditingController _fuObsCtrl = TextEditingController();

  @override
  void dispose() {
    _deviceCtrl.dispose();
    _eduCtrl.dispose();
    _wearCtrl.dispose();
    _maintCtrl.dispose();
    _fuObsCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveDelivery() async {
    await ref
        .read(appDatabaseProvider)
        .fabricationDao
        .addDeliveryAtomic(
          caseId: widget.caseId,
          deviceSummary: _deviceCtrl.text,
          patientEducation: _eduCtrl.text,
          wearingInstructions: _wearCtrl.text,
          maintenanceInstructions: _maintCtrl.text,
        );
    _deviceCtrl.clear();
    _eduCtrl.clear();
    _wearCtrl.clear();
    _maintCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Delivery record saved offline.')),
      );
    }
  }

  Future<void> _scheduleFollowUp() async {
    final DateTime scheduled = DateTime.now().toUtc().add(
      const Duration(days: 30),
    );
    await ref
        .read(appDatabaseProvider)
        .fabricationDao
        .addFollowUpAtomic(
          caseId: widget.caseId,
          patientId: widget.patientId,
          scheduledDate: scheduled,
          observations: _fuObsCtrl.text,
        );
    _fuObsCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('30-day follow-up scheduled offline.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final deliveries =
        ref.watch(caseDeliveriesProvider(widget.caseId)).valueOrNull ??
        const <DeliveryRecord>[];
    final followUps =
        ref.watch(caseFollowUpsProvider(widget.caseId)).valueOrNull ??
        const <FollowUp>[];
    final DateFormat fmt = DateFormat('d MMM yyyy');

    return _StageScroll(
      form: Column(
        children: <Widget>[
          ClinicalCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Device delivery',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _deviceCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Device summary',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _eduCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Patient education',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _wearCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Wearing instructions',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _maintCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Maintenance instructions',
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () => unawaited(_saveDelivery()),
                    child: const Text('Record delivery'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ClinicalCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Schedule follow-up (+30 days)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _fuObsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Follow-up notes / goals',
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton(
                    onPressed: () => unawaited(_scheduleFollowUp()),
                    child: const Text('Schedule follow-up'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      history: <Widget>[
        ...deliveries.map(
          (d) => ClinicalCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Delivered • ${fmt.format(d.deliveryDate.toLocal())}',
              ),
              subtitle: Text(
                '${d.deviceSummary ?? 'Device'}\nWear: ${d.wearingInstructions ?? '—'}',
              ),
            ),
          ),
        ),
        ...followUps.map(
          (f) => ClinicalCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Follow-up (${f.status}) • ${fmt.format(f.scheduledDate.toLocal())}',
              ),
              subtitle: Text(f.observations ?? 'No notes yet.'),
            ),
          ),
        ),
      ],
    );
  }
}

class _StageScroll extends StatelessWidget {
  const _StageScroll({required this.form, required this.history});
  final Widget form;
  final Iterable<Widget> history;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              form,
              const SizedBox(height: 16),
              ...history.map(
                (Widget w) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: w,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
