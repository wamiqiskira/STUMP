import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/utilities/unit_converter.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../database/daos/cases_dao.dart';
import '../../../database/database.dart';
import '../../../database/database_provider.dart';
import '../../../shared/themes/app_typography.dart';
import '../../authentication/domain/auth_models.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../cases/presentation/case_providers.dart';
import '../data/pdf_report_service.dart';
import '../domain/report_models.dart';

final StreamProviderFamily<List<Document>, String> caseDocumentsProvider =
    StreamProvider.family<List<Document>, String>(
      (Ref ref, String caseId) => ref
          .watch(appDatabaseProvider)
          .documentsDao
          .watchCaseDocuments(caseId),
    );

/// Offline PDF report generation studio covering all 13 templates (Part 16).
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key, required this.caseId});

  final String caseId;

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  PdfReportType _selectedType = PdfReportType.completeCase;
  final Set<PdfReportType> _selectedSections = <PdfReportType>{
    PdfReportType.patientRegistration,
    PdfReportType.clinicalHistory,
    PdfReportType.orthoticAssessment,
    PdfReportType.prostheticAssessment,
    PdfReportType.measurementSheet,
    PdfReportType.bilateralComparison,
    PdfReportType.anatomicalLandmarks,
    PdfReportType.photoReport,
    PdfReportType.castingReport,
    PdfReportType.fabricationInstructions,
    PdfReportType.trialFitting,
    PdfReportType.deliveryReport,
  };
  bool _isGenerating = false;

  Future<CaseReportBundle> _buildBundle(CaseListItem item) async {
    final db = ref.read(appDatabaseProvider);
    final c = item.clinicalCase;
    final pRec = item.patient;
    final AuthSession? session = ref.read(authSessionProvider).valueOrNull;
    final DateFormat dFmt = DateFormat('d MMM yyyy');

    final histories =
        await (db.select(db.clinicalHistories)
          ..where((t) => t.caseId.equals(c.id))).get();
    final assessments =
        await (db.select(db.clinicalAssessments)
          ..where((t) => t.caseId.equals(c.id))).get();
    final meas =
        await (db.select(db.measurements)
          ..where((t) => t.caseId.equals(c.id) & t.deletedAt.isNull())).get();
    final photos =
        await (db.select(db.photographs)
          ..where((t) => t.caseId.equals(c.id) & t.deletedAt.isNull())).get();
    final landmarks =
        await (db.select(db.anatomicalLandmarks)
          ..where((t) => t.deletedAt.isNull())).get();
    final castings =
        await (db.select(db.castingRecords)
          ..where((t) => t.caseId.equals(c.id) & t.deletedAt.isNull())).get();
    final fabs =
        await (db.select(db.fabricationRecords)
          ..where((t) => t.caseId.equals(c.id) & t.deletedAt.isNull())).get();
    final fits =
        await (db.select(db.fittingRecords)
          ..where((t) => t.caseId.equals(c.id) & t.deletedAt.isNull())).get();
    final dels =
        await (db.select(db.deliveryRecords)
          ..where((t) => t.caseId.equals(c.id) & t.deletedAt.isNull())).get();
    final sketches =
        await (db.select(db.anatomicalAnnotations)..where(
          (t) =>
              t.caseId.equals(c.id) &
              t.annotationType.equals('clinical_sketch') &
              t.deletedAt.isNull(),
        )).get();
    final String? sketchJson =
        sketches.isNotEmpty ? sketches.last.geometryJson : null;

    Map<String, String> decodeMap(String raw) {
      try {
        final Object? d = jsonDecode(raw);
        if (d is Map<String, Object?>) {
          return <String, String>{
            for (final MapEntry<String, Object?> e in d.entries)
              if (e.value != null && e.value.toString().trim().isNotEmpty)
                e.key.replaceAll('_', ' '): e.value.toString(),
          };
        }
      } catch (_) {
        // ignore
      }
      return <String, String>{};
    }

    final Map<String, String> historyMap =
        histories.isNotEmpty
            ? decodeMap(histories.last.structuredJson)
            : const <String, String>{};
    Map<String, String> orthoMap = const <String, String>{};
    Map<String, String> prosMap = const <String, String>{};
    for (final ClinicalAssessment a in assessments) {
      if (a.assessmentType == 'orthotic') {
        orthoMap = decodeMap(a.findingsJson);
      } else if (a.assessmentType == 'prosthetic') {
        prosMap = decodeMap(a.findingsJson);
      }
    }

    final List<ReportPhotoItem> photoItems = <ReportPhotoItem>[];
    for (final Photograph ph in photos) {
      List<int>? bytes;
      if (ph.localPath != null) {
        final File f = File(ph.localPath!);
        if (f.existsSync()) {
          bytes = await f.readAsBytes();
        }
      }
      photoItems.add(
        ReportPhotoItem(
          category: ph.category,
          capturedAt: dFmt.format(ph.capturedAt.toLocal()),
          imageBytes: bytes,
        ),
      );
    }

    return CaseReportBundle(
      clinicName: session?.clinicName ?? 'Local Offline Clinic',
      patientName: pRec.fullName,
      patientNumber: pRec.patientNumber,
      jobNumber: c.jobNumber,
      domainLabel: c.domain == 'prosthetics' ? 'Prosthetics' : 'Orthotics',
      deviceSnapshot: item.displayDevice,
      laterality: c.laterality,
      statusLabel: CaseStatus.fromValue(c.status).label,
      registrationDate: dFmt.format(c.createdAt.toLocal()),
      clinicianName: session?.fullName ?? 'Local Clinician',
      patientDetails: <String, String>{
        'Full name': pRec.fullName,
        'Patient ID': pRec.patientNumber,
        'Mobile': pRec.mobileNumber ?? '-',
        'Allergies': pRec.allergies ?? 'None recorded',
        'Medical history': pRec.medicalHistory ?? '-',
        'Surgical history': pRec.surgicalHistory ?? '-',
      },
      historyEntries: historyMap,
      orthoticFindings: orthoMap,
      prostheticFindings: prosMap,
      measurements:
          meas.map((m) {
            final String displayVal =
                m.numericValue != null
                    ? UnitConverter.formatValue(
                      UnitConverter.convert(
                        value: m.numericValue!,
                        fromUnit: m.canonicalUnit,
                        toUnit: m.displayUnit,
                      ),
                    )
                    : (m.textValue ?? '-');
            return ReportMeasurementRow(
              name: m.measurementName,
              side: m.laterality,
              value: displayVal,
              unit: m.displayUnit,
              method: m.measurementTechnique ?? '',
            );
          }).toList(),
      landmarks:
          landmarks
              .take(25)
              .map(
                (l) => ReportLandmarkRow(
                  code: l.code,
                  label: l.label,
                  coords:
                      '(${l.posX.toStringAsFixed(2)}, ${l.posY.toStringAsFixed(2)}, ${l.posZ.toStringAsFixed(2)})',
                  notes: l.notes ?? '',
                ),
              )
              .toList(),
      photos: photoItems,
      castingNotes:
          castings
              .map(
                (r) =>
                    '${r.method ?? 'Casting'} (${r.materials ?? '-'}): ${r.notes ?? ''}',
              )
              .toList(),
      fabricationNotes:
          fabs
              .map(
                (r) =>
                    '${r.materialsUsed ?? 'Fabrication'}: ${r.instructions ?? r.remarks ?? ''}',
              )
              .toList(),
      fittingNotes:
          fits
              .map(
                (r) =>
                    'Comfort ${r.comfortScore ?? '-'}/10 | Pressure: ${r.pressureAreas ?? '-'} | Gait: ${r.gaitObservations ?? '-'}',
              )
              .toList(),
      deliveryNotes:
          dels
              .map(
                (r) =>
                    '${r.deviceSummary ?? 'Delivered'} | Wear: ${r.wearingInstructions ?? '-'}',
              )
              .toList(),
      clinicalSketchJson: sketchJson,
    );
  }

  Future<void> _generateAndSave(CaseListItem item) async {
    if (_isGenerating) return;
    setState(() => _isGenerating = true);
    try {
      final CaseReportBundle bundle = await _buildBundle(item);
      final Uint8List pdfBytes = await const PdfReportService().generate(
        type: _selectedType,
        bundle: bundle,
        includedSections: _selectedSections,
      );
      final Directory docsDir = await getApplicationDocumentsDirectory();
      final Directory outDir = Directory(
        p.join(docsDir.path, 'po_clinical_media', 'reports'),
      );
      if (!await outDir.exists()) {
        await outDir.create(recursive: true);
      }
      final String fileName =
          '${item.clinicalCase.jobNumber}_${_selectedType.value}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final File outFile = File(p.join(outDir.path, fileName));
      await outFile.writeAsBytes(pdfBytes, flush: true);
      final String digest = sha256.convert(pdfBytes).toString();

      await ref
          .read(appDatabaseProvider)
          .documentsDao
          .saveGeneratedDocumentAtomic(
            patientId: item.patient.id,
            caseId: item.clinicalCase.id,
            documentType: _selectedType.value,
            title: '${_selectedType.label} — ${item.clinicalCase.jobNumber}',
            localPath: outFile.path,
            sha256Checksum: digest,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Generated offline PDF (${pdfBytes.length} bytes).'),
          ),
        );
        await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('PDF generation failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<CaseListItem?> caseAsync = ref.watch(
      caseByIdProvider(widget.caseId),
    );
    final List<Document> docs =
        ref.watch(caseDocumentsProvider(widget.caseId)).valueOrNull ??
        const <Document>[];
    final DateFormat fmt = DateFormat('d MMM yyyy, HH:mm');

    return caseAsync.when(
      loading:
          () => Scaffold(
            appBar: AppBar(title: const Text('Offline PDF Reports')),
            body: const ClinicalLoadingState(label: 'Loading case...'),
          ),
      error:
          (Object e, _) => Scaffold(
            appBar: AppBar(title: const Text('Offline PDF Reports')),
            body: Center(child: Text('Error: $e')),
          ),
      data: (CaseListItem? item) {
        if (item == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Offline PDF Reports')),
            body: Center(
              child: ClinicalEmptyState(
                icon: Icons.picture_as_pdf_outlined,
                title: 'Case not found',
                message: 'Return to cases to generate reports.',
                actionLabel: 'Back to cases',
                onAction: () => context.go('/cases'),
              ),
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('Offline PDF Reports'),
                Text(
                  '${item.patient.fullName} • ${item.clinicalCase.jobNumber}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            leading: IconButton(
              tooltip: 'Back to case',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => context.go('/cases/${widget.caseId}'),
            ),
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 840),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      ClinicalCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Select report template (13 offline templates)',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<PdfReportType>(
                              isExpanded: true,
                              initialValue: _selectedType,
                              decoration: const InputDecoration(
                                labelText: 'Report template',
                              ),
                              items:
                                  PdfReportType.values
                                      .map(
                                        (t) => DropdownMenuItem<PdfReportType>(
                                          value: t,
                                          child: Text(t.label),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (PdfReportType? v) {
                                if (v != null) {
                                  setState(() => _selectedType = v);
                                }
                              },
                            ),
                            if (_selectedType ==
                                PdfReportType.completeCase) ...<Widget>[
                              const SizedBox(height: 12),
                              Text(
                                'Include sections in complete case report:',
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children:
                                    PdfReportType.values
                                        .where(
                                          (t) =>
                                              t != PdfReportType.completeCase,
                                        )
                                        .map(
                                          (t) => FilterChip(
                                            label: Text(t.label),
                                            selected: _selectedSections
                                                .contains(t),
                                            onSelected: (bool sel) {
                                              setState(() {
                                                if (sel) {
                                                  _selectedSections.add(t);
                                                } else {
                                                  _selectedSections.remove(t);
                                                }
                                              });
                                            },
                                          ),
                                        )
                                        .toList(),
                              ),
                            ],
                            const SizedBox(height: 16),
                            Align(
                              alignment: Alignment.centerRight,
                              child: FilledButton.icon(
                                onPressed:
                                    _isGenerating
                                        ? null
                                        : () =>
                                            unawaited(_generateAndSave(item)),
                                icon: const Icon(
                                  Icons.picture_as_pdf_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  _isGenerating
                                      ? 'Generating PDF...'
                                      : 'Generate & export PDF offline',
                                ),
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
                              'Generated documents (${docs.length})',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            if (docs.isEmpty)
                              Text(
                                'No PDF reports generated for this case yet.',
                                style: theme.textTheme.bodySmall,
                              )
                            else
                              ...docs.map(
                                (Document d) => ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(
                                    Icons.description_outlined,
                                  ),
                                  title: Text(d.title),
                                  subtitle: Text(
                                    '${fmt.format(d.createdAt.toLocal())} • SHA ${d.sha256Checksum?.substring(0, 8) ?? '—'}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontFeatures:
                                          AppTypography.tabularFigures,
                                    ),
                                  ),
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
        );
      },
    );
  }
}
