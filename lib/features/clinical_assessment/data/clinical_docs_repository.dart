import '../../../database/daos/clinical_docs_dao.dart';
import '../../../database/database.dart';
import '../domain/clinical_doc_models.dart';

/// Backend-agnostic interface for visits, clinical histories, exams & notes.
abstract interface class ClinicalDocsRepository {
  Stream<List<Visit>> watchCaseVisits(String caseId);
  Future<Visit> createVisit(VisitInput input);
  Stream<List<ClinicalHistory>> watchCaseHistories(String caseId);
  Future<ClinicalHistory> saveHistory(HistoryInput input);
  Stream<List<ClinicalAssessment>> watchCaseAssessments(String caseId);
  Future<ClinicalAssessment> saveAssessment(AssessmentInput input);
  Stream<List<ClinicalNote>> watchCaseNotes(String caseId);
  Stream<List<AuditLog>> watchNoteRevisions(String noteId);
  Future<ClinicalNote> saveNote(ClinicalNoteInput input);
}

class DriftClinicalDocsRepository implements ClinicalDocsRepository {
  DriftClinicalDocsRepository(this._dao);

  final ClinicalDocsDao _dao;

  @override
  Stream<List<Visit>> watchCaseVisits(String caseId) =>
      _dao.watchCaseVisits(caseId);

  @override
  Future<Visit> createVisit(VisitInput input) => _dao.createVisitAtomic(input);

  @override
  Stream<List<ClinicalHistory>> watchCaseHistories(String caseId) =>
      _dao.watchCaseHistories(caseId);

  @override
  Future<ClinicalHistory> saveHistory(HistoryInput input) =>
      _dao.saveHistoryAtomic(input);

  @override
  Stream<List<ClinicalAssessment>> watchCaseAssessments(String caseId) =>
      _dao.watchCaseAssessments(caseId);

  @override
  Future<ClinicalAssessment> saveAssessment(AssessmentInput input) =>
      _dao.saveAssessmentAtomic(input);

  @override
  Stream<List<ClinicalNote>> watchCaseNotes(String caseId) =>
      _dao.watchCaseNotes(caseId);

  @override
  Stream<List<AuditLog>> watchNoteRevisions(String noteId) =>
      _dao.watchNoteRevisions(noteId);

  @override
  Future<ClinicalNote> saveNote(ClinicalNoteInput input) =>
      _dao.saveNoteAtomic(input);
}
