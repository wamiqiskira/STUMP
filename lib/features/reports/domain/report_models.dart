/// All 13 offline printable PDF report templates required by Part 16.
enum PdfReportType {
  patientRegistration('patient_registration', 'Patient registration'),
  clinicalHistory('clinical_history', 'Clinical history'),
  orthoticAssessment('orthotic_assessment', 'Orthotic assessment'),
  prostheticAssessment('prosthetic_assessment', 'Prosthetic assessment'),
  measurementSheet('measurement_sheet', 'Measurement sheet'),
  bilateralComparison('bilateral_comparison', 'Bilateral comparison'),
  anatomicalLandmarks(
    'anatomical_landmarks',
    'Anatomical landmark documentation',
  ),
  photoReport('photo_report', 'Photo report'),
  castingReport('casting_report', 'Casting report'),
  fabricationInstructions(
    'fabrication_instructions',
    'Fabrication instructions',
  ),
  trialFitting('trial_fitting', 'Trial fitting'),
  deliveryReport('delivery_report', 'Delivery report'),
  completeCase('complete_case', 'Complete case report');

  const PdfReportType(this.value, this.label);
  final String value;
  final String label;
}

/// Complete offline snapshot passed into [PdfReportService].
class CaseReportBundle {
  const CaseReportBundle({
    required this.clinicName,
    required this.patientName,
    required this.patientNumber,
    required this.jobNumber,
    required this.domainLabel,
    required this.deviceSnapshot,
    required this.laterality,
    required this.statusLabel,
    required this.registrationDate,
    this.clinicianName = 'Local Clinician',
    this.patientDetails = const <String, String>{},
    this.historyEntries = const <String, String>{},
    this.orthoticFindings = const <String, String>{},
    this.prostheticFindings = const <String, String>{},
    this.measurements = const <ReportMeasurementRow>[],
    this.landmarks = const <ReportLandmarkRow>[],
    this.photos = const <ReportPhotoItem>[],
    this.castingNotes = const <String>[],
    this.fabricationNotes = const <String>[],
    this.fittingNotes = const <String>[],
    this.deliveryNotes = const <String>[],
    this.clinicalSketchJson,
  });

  final String clinicName;
  final String patientName;
  final String patientNumber;
  final String jobNumber;
  final String domainLabel;
  final String deviceSnapshot;
  final String laterality;
  final String statusLabel;
  final String registrationDate;
  final String clinicianName;
  final Map<String, String> patientDetails;
  final Map<String, String> historyEntries;
  final Map<String, String> orthoticFindings;
  final Map<String, String> prostheticFindings;
  final List<ReportMeasurementRow> measurements;
  final List<ReportLandmarkRow> landmarks;
  final List<ReportPhotoItem> photos;
  final List<String> castingNotes;
  final List<String> fabricationNotes;
  final List<String> fittingNotes;
  final List<String> deliveryNotes;

  /// Optional JSON string from `ClinicalSketchDoc.toJsonString()`.
  final String? clinicalSketchJson;
}

class ReportMeasurementRow {
  const ReportMeasurementRow({
    required this.name,
    required this.side,
    required this.value,
    required this.unit,
    this.method = '',
  });

  final String name;
  final String side;
  final String value;
  final String unit;
  final String method;
}

class ReportLandmarkRow {
  const ReportLandmarkRow({
    required this.code,
    required this.label,
    required this.coords,
    this.notes = '',
  });

  final String code;
  final String label;
  final String coords;
  final String notes;
}

class ReportPhotoItem {
  const ReportPhotoItem({
    required this.category,
    required this.capturedAt,
    this.imageBytes,
  });

  final String category;
  final String capturedAt;
  final List<int>? imageBytes;
}
