import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../../core/services/id_generator.dart';
import '../../../database/daos/media_dao.dart';
import '../../../database/database.dart';
import '../domain/photo_models.dart';
import 'photo_storage_service.dart';

/// Backend-agnostic repository for clinical photography & vector annotations.
abstract class MediaRepository {
  Stream<List<Photograph>> watchCasePhotos(String caseId);
  Stream<List<Photograph>> watchPatientPhotos(String patientId);
  Future<Photograph?> getPhotoById(String photoId);
  Future<PatientConsent?> getActivePhotographyConsent(String patientId);

  Future<Photograph> captureAndSavePhoto({
    required String patientId,
    required String caseId,
    required PhotoCategory category,
    required Uint8List bytes,
    required String filename,
    String? visitId,
    String? anatomicalRegion,
    String? laterality,
    String mimeType = 'image/jpeg',
    int? widthPx,
    int? heightPx,
  });

  Future<void> updatePhotoCategory({
    required String photoId,
    required PhotoCategory category,
    String? laterality,
    String? anatomicalRegion,
  });

  Future<void> archivePhoto(String photoId);

  Stream<PhotoAnnotation?> watchLatestAnnotation(String photographId);
  Future<PhotoAnnotation?> getLatestAnnotation(String photographId);
  Future<PhotoAnnotation> saveAnnotation({
    required String photographId,
    required PhotoAnnotationHistory history,
  });
}

class DriftMediaRepository implements MediaRepository {
  DriftMediaRepository(
    this._dao, {
    PhotoStorageService? storage,
    IdGenerator? idGenerator,
  }) : _storage = storage ?? LocalPhotoStorageService(),
       _idGenerator = idGenerator ?? IdGenerator();

  final MediaDao _dao;
  final PhotoStorageService _storage;
  final IdGenerator _idGenerator;

  @override
  Stream<List<Photograph>> watchCasePhotos(String caseId) =>
      _dao.watchCasePhotos(caseId);

  @override
  Stream<List<Photograph>> watchPatientPhotos(String patientId) =>
      _dao.watchPatientPhotos(patientId);

  @override
  Future<Photograph?> getPhotoById(String photoId) =>
      _dao.getPhotoById(photoId);

  @override
  Future<PatientConsent?> getActivePhotographyConsent(String patientId) =>
      _dao.getActivePhotographyConsent(patientId);

  @override
  Future<Photograph> captureAndSavePhoto({
    required String patientId,
    required String caseId,
    required PhotoCategory category,
    required Uint8List bytes,
    required String filename,
    String? visitId,
    String? anatomicalRegion,
    String? laterality,
    String mimeType = 'image/jpeg',
    int? widthPx,
    int? heightPx,
  }) async {
    final String photoId = _idGenerator.newUuid();
    final String ext =
        p.extension(filename).isNotEmpty ? p.extension(filename) : '.jpg';
    final StoredMediaFile stored = await _storage.storeOriginalBytes(
      patientId: patientId,
      photoId: photoId,
      bytes: bytes,
      extension: ext,
    );
    final PatientConsent? consent = await _dao.getActivePhotographyConsent(
      patientId,
    );
    return _dao.savePhotoAtomic(
      NewPhotoInput(
        patientId: patientId,
        caseId: caseId,
        visitId: visitId,
        category: category,
        anatomicalRegion: anatomicalRegion,
        laterality: laterality,
        localPath: stored.localPath,
        sha256Checksum: stored.sha256Checksum,
        mimeType: mimeType,
        widthPx: widthPx,
        heightPx: heightPx,
        consentId: consent?.id,
      ),
      photoId: photoId,
    );
  }

  @override
  Future<void> updatePhotoCategory({
    required String photoId,
    required PhotoCategory category,
    String? laterality,
    String? anatomicalRegion,
  }) => _dao.updatePhotoCategoryAtomic(
    photoId: photoId,
    category: category,
    laterality: laterality,
    anatomicalRegion: anatomicalRegion,
  );

  @override
  Future<void> archivePhoto(String photoId) => _dao.archivePhotoAtomic(photoId);

  @override
  Stream<PhotoAnnotation?> watchLatestAnnotation(String photographId) =>
      _dao.watchLatestAnnotation(photographId);

  @override
  Future<PhotoAnnotation?> getLatestAnnotation(String photographId) =>
      _dao.getLatestAnnotation(photographId);

  @override
  Future<PhotoAnnotation> saveAnnotation({
    required String photographId,
    required PhotoAnnotationHistory history,
  }) => _dao.saveAnnotationAtomic(
    photographId: photographId,
    layersJson: history.toLayersJson(),
  );
}
