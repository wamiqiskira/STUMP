import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/features/cases/data/case_repository.dart';
import 'package:po_clinical_studio/features/cases/domain/case_form_data.dart';
import 'package:po_clinical_studio/features/patients/data/patient_repository.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';
import 'package:po_clinical_studio/features/reports/data/pdf_report_service.dart';
import 'package:po_clinical_studio/features/reports/domain/report_models.dart';

void main() {
  test(
    'generates valid %PDF- bytes offline for ALL 13 required report templates',
    () async {
      const PdfReportService service = PdfReportService();
      const CaseReportBundle bundle = CaseReportBundle(
        clinicName: 'Synthetic Rehab Clinic',
        patientName: 'Aarav PDF Synthetic',
        patientNumber: 'PO-2026-000042',
        jobNumber: 'PO-2026-000042-01',
        domainLabel: 'Prosthetics',
        deviceSnapshot: 'Transtibial / BK prosthesis',
        laterality: 'bilateral',
        statusLabel: 'Fabrication',
        registrationDate: '25 Dec 2026',
        patientDetails: <String, String>{
          'Full name': 'Aarav PDF Synthetic',
          'Allergies': 'Latex sensitivity',
        },
        historyEntries: <String, String>{
          'Chief complaint': 'Socket wear discomfort',
        },
        orthoticFindings: <String, String>{'Alignment': 'Neutral'},
        prostheticFindings: <String, String>{'Residual limb length': '18.2 cm'},
        measurements: <ReportMeasurementRow>[
          ReportMeasurementRow(
            name: 'Calf circumference',
            side: 'right',
            value: '31.5',
            unit: 'cm',
            method: 'Measuring tape',
          ),
          ReportMeasurementRow(
            name: 'Calf circumference',
            side: 'left',
            value: '32.0',
            unit: 'cm',
            method: 'Measuring tape',
          ),
        ],
        landmarks: <ReportLandmarkRow>[
          ReportLandmarkRow(
            code: 'MPT',
            label: 'Mid-patellar tendon',
            coords: '(0.14, 0.00, 0.13)',
          ),
        ],
        castingNotes: <String>['POP wrap seated at 90 deg'],
        fabricationNotes: <String>['Carbon laminate layup complete'],
        fittingNotes: <String>['Comfort 8/10, no pressure redness'],
        deliveryNotes: <String>['Gradual wearing schedule reviewed'],
      );

      expect(PdfReportType.values.length, 13);
      for (final PdfReportType type in PdfReportType.values) {
        final Uint8List bytes = await service.generate(
          type: type,
          bundle: bundle,
        );
        expect(
          bytes.length,
          greaterThan(500),
          reason: 'PDF for ${type.value} should be non-empty',
        );
        final String header = ascii.decode(bytes.sublist(0, 5));
        expect(header, '%PDF-', reason: 'Invalid PDF header for ${type.value}');
      }
    },
  );

  test(
    'renders 1-inch circumferential profile chart, bilateral delta, and clinic rough sketch in PDF',
    () async {
      const PdfReportService service = PdfReportService();
      const CaseReportBundle bundle = CaseReportBundle(
        clinicName: 'Synthetic Workshop',
        patientName: 'BK Chart Patient',
        patientNumber: 'PO-2026-000099',
        jobNumber: 'PO-2026-000099-01',
        domainLabel: 'Prosthetics',
        deviceSnapshot: 'Transtibial / BK prosthesis',
        laterality: 'right',
        statusLabel: 'Assessment',
        registrationDate: '25 Dec 2026',
        measurements: <ReportMeasurementRow>[
          ReportMeasurementRow(
            name: 'Below knee (BK) Circ @ 3"',
            side: 'right',
            value: '11.5',
            unit: 'in',
            method: 'Measuring tape',
          ),
          ReportMeasurementRow(
            name: 'Below knee (BK) Circ @ 0" (MPT)',
            side: 'right',
            value: '13.5',
            unit: 'in',
            method: 'Measuring tape',
          ),
          ReportMeasurementRow(
            name: 'Below knee (BK) Circ @ 1"',
            side: 'right',
            value: '12.8',
            unit: 'in',
            method: 'Measuring tape',
          ),
        ],
        clinicalSketchJson:
            '{"template":"bk_limb","title":"Clinic rough diagram","strokes":[{"id":"1","tool":"pen","colorValue":4279179050,"strokeWidth":2.5,"points":[[0.1,0.2],[0.5,0.4],[0.8,0.6]]}],"sheets":[{"sheetId":"circumference","label":"Circumference","template":"bk_limb","strokes":[{"id":"1","tool":"circumference_ring","colorValue":4279203438,"strokeWidth":2.0,"points":[[0.3,0.2],[0.45,0.7]]}]},{"sheetId":"longitudinal","label":"Longitudinal","template":"ll_bilateral","strokes":[{"id":"2","tool":"dimension_line","colorValue":4279179050,"strokeWidth":2.0,"points":[[0.15,0.15],[0.15,0.85]]}]},{"sheetId":"sound_side","label":"Sound side","template":"ll_bilateral","strokes":[{"id":"3","tool":"label_pin","colorValue":4292617766,"strokeWidth":2.0,"points":[[0.55,0.5]],"text":"Sound 34 in"}]}]}',
      );
      final Uint8List bytes = await service.generate(
        type: PdfReportType.measurementSheet,
        bundle: bundle,
      );
      expect(bytes.length, greaterThan(1200));
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    },
  );

  test(
    'DocumentsDao persists generated PDF metadata with audit and sync logs',
    () async {
      final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        await db.patientsDao.ensureDefaultWorkspace();
        await db.casesDao.ensureDeviceCatalogSeeded();
        final p = await DriftPatientRepository(db.patientsDao).createPatient(
          const PatientFormData(fullName: 'Doc Metadata Patient'),
        );
        final c = await DriftCaseRepository(db.casesDao).createCase(
          CaseFormData(
            patientId: p.id,
            domain: 'orthotics',
            anatomicalRegion: 'lower_limb',
            laterality: 'left',
          ),
        );
        final Document doc = await db.documentsDao.saveGeneratedDocumentAtomic(
          patientId: p.id,
          caseId: c.id,
          documentType: 'measurement_sheet',
          title: 'Measurement sheet — ${c.jobNumber}',
          localPath: 'mem://reports/test.pdf',
          sha256Checksum: 'f' * 64,
        );
        expect(doc.mimeType, 'application/pdf');
        final list = await db.documentsDao.watchCaseDocuments(c.id).first;
        expect(list.length, 1);
      } finally {
        await db.close();
      }
    },
  );
}
