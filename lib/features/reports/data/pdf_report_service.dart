import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/report_models.dart';

/// Pure offline PDF generation engine supporting all 13 clinical report templates (Part 16).
class PdfReportService {
  const PdfReportService();

  Future<Uint8List> generate({
    required PdfReportType type,
    required CaseReportBundle bundle,
    Set<PdfReportType>? includedSections,
  }) async {
    final pw.Document doc = pw.Document(
      title: '${type.label} - ${bundle.jobNumber}',
      author: bundle.clinicianName,
      creator: 'P&O Clinical Studio',
    );

    final List<PdfReportType> sectionsToRender =
        type == PdfReportType.completeCase
            ? (includedSections ??
                    const <PdfReportType>{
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
                    })
                .toList()
            : <PdfReportType>[type];

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (pw.Context ctx) => _buildHeader(bundle, type),
        footer: (pw.Context ctx) => _buildFooter(ctx, bundle),
        build: (pw.Context ctx) {
          final List<pw.Widget> content = <pw.Widget>[
            _buildCaseSummaryBox(bundle),
            pw.SizedBox(height: 14),
          ];

          for (final PdfReportType sec in sectionsToRender) {
            content.addAll(_renderSection(sec, bundle));
            content.add(pw.SizedBox(height: 12));
          }

          content.add(_buildSignatureBlock(bundle));
          return content;
        },
      ),
    );

    return doc.save();
  }

  pw.Widget _buildHeader(CaseReportBundle b, PdfReportType type) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.teal700, width: 1.5),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: <pw.Widget>[
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              pw.Text(
                b.clinicName,
                style: const pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.teal800,
                ),
              ),
              pw.Text(
                'P&O Clinical Studio - ${type.label}',
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
              ),
            ],
          ),
          pw.Text(
            b.jobNumber,
            style: const pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildFooter(pw.Context ctx, CaseReportBundle b) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Text(
            'Generated offline | ${b.patientNumber} | Confidential clinical record',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
          pw.Text(
            'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildCaseSummaryBox(CaseReportBundle b) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Wrap(
        spacing: 24,
        runSpacing: 6,
        children: <pw.Widget>[
          _kv('Patient', b.patientName),
          _kv('Patient ID', b.patientNumber),
          _kv('Job No.', b.jobNumber),
          _kv('Domain', b.domainLabel),
          _kv('Device', b.deviceSnapshot),
          _kv('Laterality', b.laterality),
          _kv('Status', b.statusLabel),
          _kv('Registered', b.registrationDate),
          _kv('Clinician', b.clinicianName),
        ],
      ),
    );
  }

  pw.Widget _kv(String k, String v) {
    return pw.RichText(
      text: pw.TextSpan(
        style: const pw.TextStyle(fontSize: 9, color: PdfColors.black),
        children: <pw.InlineSpan>[
          pw.TextSpan(
            text: '$k: ',
            style: const pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.TextSpan(text: v),
        ],
      ),
    );
  }

  List<pw.Widget> _renderSection(PdfReportType sec, CaseReportBundle b) {
    switch (sec) {
      case PdfReportType.patientRegistration:
        return _keyValueSection(
          'Patient registration details',
          b.patientDetails,
        );
      case PdfReportType.clinicalHistory:
        return _keyValueSection('Clinical history', b.historyEntries);
      case PdfReportType.orthoticAssessment:
        return _keyValueSection('Orthotic assessment', b.orthoticFindings);
      case PdfReportType.prostheticAssessment:
        return _keyValueSection('Prosthetic assessment', b.prostheticFindings);
      case PdfReportType.measurementSheet:
        final List<ReportMeasurementRow> sorted =
            List<ReportMeasurementRow>.from(b.measurements)..sort((a, z) {
              final bool aCirc = a.name.contains('Circ @');
              final bool zCirc = z.name.contains('Circ @');
              if (aCirc != zCirc) return aCirc ? -1 : 1;
              if (aCirc && zCirc) {
                final double aOff = _extractStationOffset(a.name);
                final double zOff = _extractStationOffset(z.name);
                return aOff.compareTo(zOff);
              }
              return a.name.compareTo(z.name);
            });
        final List<ReportMeasurementRow> circRows =
            sorted.where((m) => m.name.contains('Circ @')).toList();
        return <pw.Widget>[
          _sectionTitle('Measurement sheet'),
          if (sorted.isEmpty)
            pw.Text(
              'No measurements recorded yet.',
              style: const pw.TextStyle(fontSize: 9),
            )
          else ...<pw.Widget>[
            if (circRows.length >= 2) ...<pw.Widget>[
              _buildCircProfileChart(circRows),
              pw.SizedBox(height: 10),
            ],
            pw.TableHelper.fromTextArray(
              headerStyle: const pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.teal50),
              headers: const <String>[
                'Measurement',
                'Side',
                'Value',
                'Unit',
                'Method',
              ],
              data:
                  sorted
                      .map(
                        (m) => <String>[
                          m.name,
                          m.side,
                          m.value,
                          m.unit,
                          m.method,
                        ],
                      )
                      .toList(),
            ),
          ],
        ];
      case PdfReportType.bilateralComparison:
        final Map<String, Map<String, String>> grouped =
            <String, Map<String, String>>{};
        for (final ReportMeasurementRow m in b.measurements) {
          grouped.putIfAbsent(m.name, () => <String, String>{});
          grouped[m.name]![m.side.toLowerCase()] = '${m.value} ${m.unit}';
        }
        return <pw.Widget>[
          _sectionTitle('Bilateral comparison'),
          if (grouped.isEmpty)
            pw.Text(
              'No bilateral measurement entries recorded.',
              style: const pw.TextStyle(fontSize: 9),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: const pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.teal50),
              headers: const <String>['Measurement', 'Right', 'Left'],
              data:
                  grouped.entries
                      .map(
                        (e) => <String>[
                          e.key,
                          e.value['right'] ?? '-',
                          e.value['left'] ?? '-',
                        ],
                      )
                      .toList(),
            ),
        ];
      case PdfReportType.anatomicalLandmarks:
        return <pw.Widget>[
          _sectionTitle('Anatomical landmark documentation'),
          if (b.landmarks.isEmpty)
            pw.Text(
              'No anatomical landmarks documented.',
              style: const pw.TextStyle(fontSize: 9),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: const pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: const <String>[
                'Code',
                'Landmark',
                'Coordinates',
                'Notes',
              ],
              data:
                  b.landmarks
                      .map((l) => <String>[l.code, l.label, l.coords, l.notes])
                      .toList(),
            ),
        ];
      case PdfReportType.photoReport:
        return <pw.Widget>[
          _sectionTitle('Clinical photography report'),
          if (b.photos.isEmpty)
            pw.Text(
              'No clinical photographs attached.',
              style: const pw.TextStyle(fontSize: 9),
            )
          else
            pw.Wrap(
              spacing: 12,
              runSpacing: 12,
              children:
                  b.photos.map((ReportPhotoItem p) {
                    pw.Widget preview = pw.Container(
                      width: 140,
                      height: 100,
                      color: PdfColors.grey200,
                      alignment: pw.Alignment.center,
                      child: pw.Text(
                        'Image unavailable',
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    );
                    if (p.imageBytes != null && p.imageBytes!.isNotEmpty) {
                      try {
                        preview = pw.Image(
                          pw.MemoryImage(Uint8List.fromList(p.imageBytes!)),
                          width: 140,
                          height: 100,
                          fit: pw.BoxFit.contain,
                        );
                      } catch (_) {
                        // keep fallback box if unsupported image format
                      }
                    }
                    return pw.Container(
                      width: 150,
                      padding: const pw.EdgeInsets.all(4),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey300),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: <pw.Widget>[
                          preview,
                          pw.SizedBox(height: 4),
                          pw.Text(
                            '${p.category} | ${p.capturedAt}',
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
            ),
        ];
      case PdfReportType.castingReport:
        return _bulletSection('Casting report', b.castingNotes);
      case PdfReportType.fabricationInstructions:
        return _bulletSection('Fabrication instructions', b.fabricationNotes);
      case PdfReportType.trialFitting:
        return _bulletSection('Trial & fitting observations', b.fittingNotes);
      case PdfReportType.deliveryReport:
        return _bulletSection('Delivery & patient education', b.deliveryNotes);
      case PdfReportType.completeCase:
        return const <pw.Widget>[];
    }
  }

  pw.Widget _sectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Text(
        title,
        style: const pw.TextStyle(
          fontSize: 12,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.teal800,
        ),
      ),
    );
  }

  List<pw.Widget> _keyValueSection(String title, Map<String, String> data) {
    return <pw.Widget>[
      _sectionTitle(title),
      if (data.isEmpty)
        pw.Text(
          'No entries recorded for this section.',
          style: const pw.TextStyle(fontSize: 9),
        )
      else
        pw.TableHelper.fromTextArray(
          headerStyle: const pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            fontSize: 9,
          ),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headers: const <String>['Field', 'Recorded value'],
          data:
              data.entries
                  .map((e) => <String>[e.key, e.value.isEmpty ? '-' : e.value])
                  .toList(),
        ),
    ];
  }

  List<pw.Widget> _bulletSection(String title, List<String> lines) {
    return <pw.Widget>[
      _sectionTitle(title),
      if (lines.isEmpty)
        pw.Text(
          'No records documented for this stage.',
          style: const pw.TextStyle(fontSize: 9),
        )
      else
        ...lines.map(
          (l) => pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.Text('- $l', style: const pw.TextStyle(fontSize: 9)),
          ),
        ),
    ];
  }

  pw.Widget _buildSignatureBlock(CaseReportBundle b) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 18),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          _sigLine('Clinician: ${b.clinicianName}'),
          _sigLine('Patient / Guardian Signature'),
        ],
      ),
    );
  }

  pw.Widget _sigLine(String label) {
    return pw.Container(
      width: 220,
      padding: const pw.EdgeInsets.only(top: 24),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: PdfColors.grey600)),
      ),
      child: pw.Text(label, style: const pw.TextStyle(fontSize: 9)),
    );
  }

  /// Extracts numerical offset from names like `Below knee (BK) Circ @ 3"`.
  double _extractStationOffset(String name) {
    final Match? m = RegExp(r'@\s*([0-9]+(?:\.[0-9]+)?)').firstMatch(name);
    if (m == null) return 9999;
    return double.tryParse(m.group(1)!) ?? 9999;
  }

  /// Printable vector horizontal bar profile of circumferential station levels.
  pw.Widget _buildCircProfileChart(List<ReportMeasurementRow> rows) {
    double maxVal = 1.0;
    for (final ReportMeasurementRow r in rows) {
      final double v = double.tryParse(r.value) ?? 0.0;
      if (v > maxVal) maxVal = v;
    }
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(
            'Circumferential station profile',
            style: const pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.teal800,
            ),
          ),
          pw.SizedBox(height: 6),
          ...rows.map((ReportMeasurementRow r) {
            final double v = double.tryParse(r.value) ?? 0.0;
            final double frac = (v / maxVal).clamp(0.05, 1.0);
            final String shortLabel =
                r.name.contains('@')
                    ? r.name.substring(r.name.indexOf('@') + 1).trim()
                    : r.name;
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Row(
                children: <pw.Widget>[
                  pw.SizedBox(
                    width: 96,
                    child: pw.Text(
                      '$shortLabel (${r.side})',
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.LayoutBuilder(
                      builder: (pw.Context ctx, pw.BoxConstraints? bc) {
                        final double maxW = bc?.maxWidth ?? 200;
                        return pw.Stack(
                          children: <pw.Widget>[
                            pw.Container(
                              height: 9,
                              width: maxW,
                              color: PdfColors.grey100,
                            ),
                            pw.Container(
                              height: 9,
                              width: maxW * frac,
                              color: PdfColors.teal600,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  pw.SizedBox(width: 6),
                  pw.SizedBox(
                    width: 52,
                    child: pw.Text(
                      '${r.value} ${r.unit}',
                      textAlign: pw.TextAlign.right,
                      style: const pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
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
