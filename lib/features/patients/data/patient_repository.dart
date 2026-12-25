import '../../../database/daos/patients_dao.dart';
import '../../../database/database.dart';
import '../domain/patient_form_data.dart';

/// Backend-agnostic repository interface for patient operations.
abstract interface class PatientRepository {
  Stream<List<PatientListItem>> watchPatients({
    String query,
    PatientFilter filter,
    PatientSort sort,
  });

  Stream<Patient?> watchPatientById(String patientId);
  Future<Patient?> getPatientById(String patientId);
  Stream<List<PatientConsent>> watchPatientConsents(String patientId);
  Future<List<PatientConsent>> getPatientConsents(String patientId);
  Stream<List<Case>> watchPatientCases(String patientId);
  Stream<List<Measurement>> watchPatientMeasurements(String patientId);
  Stream<List<ClinicalHistory>> watchPatientHistories(String patientId);
  Stream<List<Photograph>> watchPatientPhotographs(String patientId);
  Stream<List<Document>> watchPatientDocuments(String patientId);
  Stream<List<FollowUp>> watchPatientFollowUps(String patientId);
  Stream<List<AuditLog>> watchPatientAuditLogs(String patientId);

  Future<String> previewNextPatientNumber({DateTime? registrationDate});
  Future<List<Profile>> listActiveClinicians();
  Future<Patient> createPatient(PatientFormData data);
  Future<Patient> updatePatient({
    required String patientId,
    required PatientFormData data,
  });
  Future<void> touchLastAccessed(String patientId);
  Future<void> archivePatient({required String patientId, String? reason});
}

/// Offline-first Drift SQLite implementation of [PatientRepository].
class DriftPatientRepository implements PatientRepository {
  DriftPatientRepository(this._dao);

  final PatientsDao _dao;

  @override
  Stream<List<PatientListItem>> watchPatients({
    String query = '',
    PatientFilter filter = PatientFilter.all,
    PatientSort sort = PatientSort.recentlyAccessed,
  }) {
    return _dao.watchPatients(query: query, filter: filter, sort: sort);
  }

  @override
  Stream<Patient?> watchPatientById(String patientId) =>
      _dao.watchPatientById(patientId);

  @override
  Future<Patient?> getPatientById(String patientId) =>
      _dao.getPatientById(patientId);

  @override
  Stream<List<PatientConsent>> watchPatientConsents(String patientId) =>
      _dao.watchPatientConsents(patientId);

  @override
  Future<List<PatientConsent>> getPatientConsents(String patientId) =>
      _dao.getPatientConsents(patientId);

  @override
  Stream<List<Case>> watchPatientCases(String patientId) =>
      _dao.watchPatientCases(patientId);

  @override
  Stream<List<Measurement>> watchPatientMeasurements(String patientId) =>
      _dao.watchPatientMeasurements(patientId);

  @override
  Stream<List<ClinicalHistory>> watchPatientHistories(String patientId) =>
      _dao.watchPatientHistories(patientId);

  @override
  Stream<List<Photograph>> watchPatientPhotographs(String patientId) =>
      _dao.watchPatientPhotographs(patientId);

  @override
  Stream<List<Document>> watchPatientDocuments(String patientId) =>
      _dao.watchPatientDocuments(patientId);

  @override
  Stream<List<FollowUp>> watchPatientFollowUps(String patientId) =>
      _dao.watchPatientFollowUps(patientId);

  @override
  Stream<List<AuditLog>> watchPatientAuditLogs(String patientId) =>
      _dao.watchPatientAuditLogs(patientId);

  @override
  Future<String> previewNextPatientNumber({DateTime? registrationDate}) =>
      _dao.previewNextPatientNumber(registrationDate: registrationDate);

  @override
  Future<List<Profile>> listActiveClinicians() => _dao.listActiveClinicians();

  @override
  Future<Patient> createPatient(PatientFormData data) =>
      _dao.createPatientAtomic(data);

  @override
  Future<Patient> updatePatient({
    required String patientId,
    required PatientFormData data,
  }) => _dao.updatePatientAtomic(patientId: patientId, data: data);

  @override
  Future<void> touchLastAccessed(String patientId) =>
      _dao.touchLastAccessed(patientId);

  @override
  Future<void> archivePatient({required String patientId, String? reason}) =>
      _dao.softDeletePatient(patientId: patientId, reason: reason);
}
