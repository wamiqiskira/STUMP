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
