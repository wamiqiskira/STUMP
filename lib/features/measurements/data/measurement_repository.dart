import '../../../database/daos/measurements_dao.dart';
import '../../../database/database.dart';
import '../domain/measurement_models.dart';

/// Backend-agnostic interface for templates and recorded measurements.
abstract interface class MeasurementRepository {
  Stream<List<TemplateWithFields>> watchTemplates({
    String query = '',
    String? domain,
    String? reviewStatus,
  });
  Future<TemplateWithFields?> getTemplateWithFields(String templateId);
  Future<MeasurementTemplate> createTemplate({
    required String name,
    required String domain,
    required String anatomicalRegion,
    String applicableLaterality = 'bilateral',
    String? deviceId,
    String? authorName,
    String? sourceRef,
    String license = 'CC-BY-4.0',
    required List<TemplateFieldDraft> fields,
  });
  Future<TemplateVersion> createTemplateRevision({
    required String templateId,
    required String versionLabel,
    String? changelog,
    required List<TemplateFieldDraft> fields,
  });
  Future<void> archiveTemplate(String templateId);

  Stream<List<Measurement>> watchCaseMeasurements(String caseId);
  Stream<List<MeasurementRevision>> watchMeasurementRevisions(
    String measurementId,
  );
  Future<Measurement> saveMeasurement(MeasurementEntryInput input);
}

/// Offline-first Drift SQLite implementation of [MeasurementRepository].
class DriftMeasurementRepository implements MeasurementRepository {
  DriftMeasurementRepository(this._dao);

  final MeasurementsDao _dao;

  @override
  Stream<List<TemplateWithFields>> watchTemplates({
    String query = '',
    String? domain,
    String? reviewStatus,
  }) => _dao.watchTemplates(
    query: query,
    domain: domain,
    reviewStatus: reviewStatus,
  );

  @override
  Future<TemplateWithFields?> getTemplateWithFields(String templateId) =>
      _dao.getTemplateWithFields(templateId);

  @override
  Future<MeasurementTemplate> createTemplate({
    required String name,
    required String domain,
    required String anatomicalRegion,
    String applicableLaterality = 'bilateral',
    String? deviceId,
    String? authorName,
    String? sourceRef,
    String license = 'CC-BY-4.0',
    required List<TemplateFieldDraft> fields,
  }) => _dao.createTemplateAtomic(
    name: name,
    domain: domain,
    anatomicalRegion: anatomicalRegion,
    applicableLaterality: applicableLaterality,
    deviceId: deviceId,
    authorName: authorName,
    sourceRef: sourceRef,
    license: license,
    fields: fields,
  );

  @override
  Future<TemplateVersion> createTemplateRevision({
    required String templateId,
    required String versionLabel,
    String? changelog,
    required List<TemplateFieldDraft> fields,
  }) => _dao.createTemplateRevisionAtomic(
    templateId: templateId,
    versionLabel: versionLabel,
    changelog: changelog,
    fields: fields,
  );

  @override
  Future<void> archiveTemplate(String templateId) =>
      _dao.archiveTemplate(templateId: templateId);

  @override
  Stream<List<Measurement>> watchCaseMeasurements(String caseId) =>
      _dao.watchCaseMeasurements(caseId);

  @override
  Stream<List<MeasurementRevision>> watchMeasurementRevisions(
    String measurementId,
  ) => _dao.watchMeasurementRevisions(measurementId);

  @override
  Future<Measurement> saveMeasurement(MeasurementEntryInput input) =>
      _dao.saveMeasurementAtomic(input);
}
