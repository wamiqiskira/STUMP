import '../../../database/daos/anatomy_dao.dart';
import '../../../database/database.dart';
import '../domain/anatomy_models.dart';

/// Backend-agnostic repository for 3D anatomical landmarks and annotations.
abstract class AnatomyRepository {
  Future<void> ensureStandardLandmarksSeeded();
  Stream<List<AnatomicalLandmark>> watchLandmarksForModel(String modelId);
  Future<List<AnatomicalLandmark>> getLandmarksForModel(String modelId);

  Future<AnatomicalLandmark> createCustomLandmark({
    required String clinicId,
    required String? patientId,
    required String modelId,
    required String code,
    required String label,
    required String anatomicalRegion,
    required String laterality,
    required Vec3 position,
    String? notes,
  });

  Future<void> renameCustomLandmark({
    required String landmarkId,
    required String newLabel,
    String? newNotes,
  });

  Future<void> deleteCustomLandmark(String landmarkId);

  Stream<List<AnatomicalAnnotation>> watchCaseAnnotations(
    String caseId, {
    String? modelId,
  });

  Future<AnatomicalAnnotation> createAnnotation({
    required String caseId,
    required String modelId,
    required String annotationType,
    required AnatomyAnnotationGeometry geometry,
    String? landmarkId,
    String? notes,
  });

  Future<void> deleteAnnotation(String annotationId);
}

class DriftAnatomyRepository implements AnatomyRepository {
  DriftAnatomyRepository(this._dao);

  final AnatomyDao _dao;

  @override
  Future<void> ensureStandardLandmarksSeeded() =>
      _dao.ensureStandardLandmarksSeeded();

  @override
  Stream<List<AnatomicalLandmark>> watchLandmarksForModel(String modelId) =>
      _dao.watchLandmarksForModel(modelId);

  @override
  Future<List<AnatomicalLandmark>> getLandmarksForModel(String modelId) =>
      _dao.getLandmarksForModel(modelId);

  @override
  Future<AnatomicalLandmark> createCustomLandmark({
    required String clinicId,
    required String? patientId,
    required String modelId,
    required String code,
    required String label,
    required String anatomicalRegion,
    required String laterality,
    required Vec3 position,
    String? notes,
  }) => _dao.createCustomLandmarkAtomic(
    clinicId: clinicId,
    patientId: patientId,
    modelId: modelId,
    code: code,
    label: label,
    anatomicalRegion: anatomicalRegion,
    laterality: laterality,
    position: position,
    notes: notes,
  );

  @override
  Future<void> renameCustomLandmark({
    required String landmarkId,
    required String newLabel,
    String? newNotes,
  }) => _dao.renameCustomLandmarkAtomic(
    landmarkId: landmarkId,
    newLabel: newLabel,
    newNotes: newNotes,
  );

  @override
  Future<void> deleteCustomLandmark(String landmarkId) =>
      _dao.deleteCustomLandmarkAtomic(landmarkId);

  @override
  Stream<List<AnatomicalAnnotation>> watchCaseAnnotations(
    String caseId, {
    String? modelId,
  }) => _dao.watchCaseAnnotations(caseId, modelId: modelId);

  @override
  Future<AnatomicalAnnotation> createAnnotation({
    required String caseId,
    required String modelId,
    required String annotationType,
    required AnatomyAnnotationGeometry geometry,
    String? landmarkId,
    String? notes,
  }) => _dao.createAnnotationAtomic(
    caseId: caseId,
    modelId: modelId,
    annotationType: annotationType,
    geometry: geometry,
    landmarkId: landmarkId,
    notes: notes,
  );

  @override
  Future<void> deleteAnnotation(String annotationId) =>
      _dao.deleteAnnotationAtomic(annotationId);
}
