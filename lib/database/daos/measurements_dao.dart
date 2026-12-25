import 'dart:async' show StreamSubscription, unawaited;
import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/constants/clinical_constants.dart';
import '../../core/services/id_generator.dart';
import '../../core/utilities/unit_converter.dart';
import '../../features/measurements/domain/measurement_models.dart';
import '../../features/templates/data/starter_templates_seed.dart';
import '../database.dart';
import '../tables/clinical_tables.dart';
import '../tables/core_tables.dart';
import '../tables/platform_tables.dart';
import 'patients_dao.dart' show PatientWorkspaceDefaults;

part 'measurements_dao.g.dart';

/// Normalized offline-first DAO for Measurements & Versioned Templates (Parts 8 & 9).
@DriftAccessor(
  tables: <Type>[
    Clinics,
    Profiles,
    Patients,
    Cases,
    Devices,
    MeasurementTemplates,
    TemplateVersions,
    TemplateMeasurements,
    Measurements,
    MeasurementRevisions,
    AuditLogs,
    SyncOperations,
  ],
)
class MeasurementsDao extends DatabaseAccessor<AppDatabase>
    with _$MeasurementsDaoMixin {
  MeasurementsDao(super.db, {IdGenerator? idGenerator})
    : _idGenerator = idGenerator ?? IdGenerator();

  final IdGenerator _idGenerator;

  String? _cleanNullable(String? raw) {
    if (raw == null) return null;
    final String trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Idempotently seeds all 25 starter templates explicitly marked `DRAFT`.
  Future<void> ensureStarterTemplatesSeeded() async {
    await transaction<void>(() async {
      for (final SeedTemplate tpl in StarterTemplatesSeed.templates) {
        await into(measurementTemplates).insert(
          MeasurementTemplatesCompanion.insert(
            id: tpl.id,
            deviceId: Value<String?>(tpl.deviceId),
            name: tpl.name,
            domain: tpl.domain,
            anatomicalRegion: tpl.anatomicalRegion,
            applicableLaterality: Value<String>(tpl.applicableLaterality),
            reviewStatus: const Value<String>('draft'),
            authorName: const Value<String?>(
              StarterTemplatesSeed.defaultAuthor,
            ),
            sourceRef: const Value<String?>(
              StarterTemplatesSeed.defaultSourceRef,
            ),
            license: const Value<String>('CC-BY-4.0'),
            syncState: const Value<String>('seeded'),
          ),
          mode: InsertMode.insertOrIgnore,
        );

        await into(templateVersions).insert(
          TemplateVersionsCompanion.insert(
            id: tpl.versionId,
            templateId: tpl.id,
            versionNumber: 1,
            versionLabel: '0.1.0-draft',
            changelog: const Value<String?>(
              'Initial configurable DRAFT starter structure',
            ),
            isPublished: const Value<bool>(false),
          ),
          mode: InsertMode.insertOrIgnore,
        );

        for (int i = 0; i < tpl.fields.length; i++) {
          final SeedTemplateField f = tpl.fields[i];
          await into(templateMeasurements).insert(
            TemplateMeasurementsCompanion.insert(
              id: '${tpl.versionId}-f${i + 1}',
              templateVersionId: tpl.versionId,
              sortOrder: i,
              code: f.code,
              label: f.label,
              measurementType: f.type,
              measurementMethod: f.method,
              canonicalUnit: f.canonicalUnit,
              allowedUnitsJson: Value<String>(f.allowedUnitsJson),
              isRequired: Value<bool>(f.isRequired),
              patientPosition: Value<String?>(f.position),
              landmarkCode: Value<String?>(f.landmarkCode),
              instructions: Value<String?>(f.instructions),
              validationRulesJson: Value<String>(f.validationRulesJson),
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
      }
    });
  }

  /// Watches all templates joined with their latest immutable version & fields.
  Stream<List<TemplateWithFields>> watchTemplates({
    String query = '',
    String? domain,
    String? reviewStatus,
  }) {
    final Stream<List<MeasurementTemplate>> tplsStream =
        (select(measurementTemplates)
              ..where((t) => t.deletedAt.isNull())
              ..orderBy(<OrderingTerm Function($MeasurementTemplatesTable)>[
                (t) => OrderingTerm.asc(t.domain),
                (t) => OrderingTerm.asc(t.name),
              ]))
            .watch();
    final Stream<List<TemplateVersion>> versionsStream =
        (select(templateVersions)).watch();
    final Stream<List<TemplateMeasurement>> fieldsStream =
        (select(templateMeasurements)
          ..orderBy(<OrderingTerm Function($TemplateMeasurementsTable)>[
            (t) => OrderingTerm.asc(t.sortOrder),
          ])).watch();

    final String q = query.trim().toLowerCase();

    return _combineLatest3(tplsStream, versionsStream, fieldsStream, (
      List<MeasurementTemplate> tpls,
      List<TemplateVersion> versions,
      List<TemplateMeasurement> fields,
    ) {
      final Map<String, TemplateVersion> latestVersionByTpl =
          <String, TemplateVersion>{};
      for (final TemplateVersion v in versions) {
        final TemplateVersion? current = latestVersionByTpl[v.templateId];
        if (current == null || v.versionNumber > current.versionNumber) {
          latestVersionByTpl[v.templateId] = v;
        }
      }

      final Map<String, List<TemplateMeasurement>> fieldsByVersion =
          <String, List<TemplateMeasurement>>{};
      for (final TemplateMeasurement f in fields) {
        fieldsByVersion
            .putIfAbsent(f.templateVersionId, () => <TemplateMeasurement>[])
            .add(f);
      }

      final List<TemplateWithFields> result = <TemplateWithFields>[];
      for (final MeasurementTemplate tpl in tpls) {
        if (domain != null && domain.isNotEmpty && tpl.domain != domain) {
          continue;
        }
        if (reviewStatus != null &&
            reviewStatus.isNotEmpty &&
            tpl.reviewStatus != reviewStatus) {
          continue;
        }
        if (q.isNotEmpty) {
          final bool hit =
              tpl.name.toLowerCase().contains(q) ||
              tpl.domain.toLowerCase().contains(q) ||
              tpl.anatomicalRegion.toLowerCase().contains(q);
          if (!hit) continue;
        }
        final TemplateVersion? latest = latestVersionByTpl[tpl.id];
        if (latest == null) continue;
        result.add(
          TemplateWithFields(
            template: tpl,
            version: latest,
            fields: fieldsByVersion[latest.id] ?? const <TemplateMeasurement>[],
          ),
        );
      }
      return result;
    });
  }

  Future<TemplateWithFields?> getTemplateWithFields(String templateId) async {
    final MeasurementTemplate? tpl =
        await (select(measurementTemplates)..where(
          (t) => t.id.equals(templateId) & t.deletedAt.isNull(),
        )).getSingleOrNull();
    if (tpl == null) return null;

    final List<TemplateVersion> versions =
        await (select(templateVersions)
              ..where((t) => t.templateId.equals(templateId))
              ..orderBy(<OrderingTerm Function($TemplateVersionsTable)>[
                (t) => OrderingTerm.desc(t.versionNumber),
              ]))
            .get();
    if (versions.isEmpty) return null;

    final TemplateVersion latest = versions.first;
    final List<TemplateMeasurement> fields =
        await (select(templateMeasurements)
              ..where((t) => t.templateVersionId.equals(latest.id))
              ..orderBy(<OrderingTerm Function($TemplateMeasurementsTable)>[
                (t) => OrderingTerm.asc(t.sortOrder),
              ]))
            .get();
    return TemplateWithFields(template: tpl, version: latest, fields: fields);
  }

  /// Creates a new custom template (always `draft` until qualified review).
  Future<MeasurementTemplate> createTemplateAtomic({
    required String name,
    required String domain,
    required String anatomicalRegion,
    String applicableLaterality = 'bilateral',
    String? deviceId,
    String? authorName,
    String? sourceRef,
    String license = 'CC-BY-4.0',
    required List<TemplateFieldDraft> fields,
    String clinicId = PatientWorkspaceDefaults.defaultClinicId,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    final String cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Template name is required.');
    }
    if (fields.isEmpty) {
      throw ArgumentError('Add at least one measurement field.');
    }

    return transaction<MeasurementTemplate>(() async {
      final String templateId = _idGenerator.newUuid();
      final String versionId = _idGenerator.newUuid();
      final DateTime now = DateTime.now().toUtc();

      await into(measurementTemplates).insert(
        MeasurementTemplatesCompanion.insert(
          id: templateId,
          clinicId: Value<String?>(clinicId),
          deviceId: Value<String?>(_cleanNullable(deviceId)),
          name: cleanName,
          domain: domain,
          anatomicalRegion: anatomicalRegion,
          applicableLaterality: Value<String>(applicableLaterality),
          reviewStatus: const Value<String>('draft'),
          authorName: Value<String?>(_cleanNullable(authorName)),
          sourceRef: Value<String?>(_cleanNullable(sourceRef)),
          license: Value<String>(_cleanNullable(license) ?? 'CC-BY-4.0'),
          revision: const Value<int>(1),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      await into(templateVersions).insert(
        TemplateVersionsCompanion.insert(
          id: versionId,
          templateId: templateId,
          versionNumber: 1,
          versionLabel: '0.1.0-draft',
          changelog: const Value<String?>('Initial template creation'),
          isPublished: const Value<bool>(false),
          createdAt: Value<DateTime>(now),
        ),
      );

      await _insertTemplateFields(versionId, fields);

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'measurement_templates',
          entityId: templateId,
          action: 'create',
          summary:
              'Created DRAFT template $cleanName (${fields.length} fields)',
          createdAt: Value<DateTime>(now),
        ),
      );

      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'measurement_templates:$templateId:insert:r1',
          entityType: 'measurement_templates',
          entityId: templateId,
          operationType: 'insert',
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{'id': templateId, 'name': cleanName}),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      return (select(measurementTemplates)
        ..where((t) => t.id.equals(templateId))).getSingle();
    });
  }

  /// Appends a new immutable version snapshot without mutating previous versions.
  Future<TemplateVersion> createTemplateRevisionAtomic({
    required String templateId,
    required String versionLabel,
    String? changelog,
    required List<TemplateFieldDraft> fields,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    if (fields.isEmpty) {
      throw ArgumentError('Add at least one measurement field.');
    }
    return transaction<TemplateVersion>(() async {
      final MeasurementTemplate tpl =
          await (select(measurementTemplates)
            ..where((t) => t.id.equals(templateId))).getSingle();

      final List<TemplateVersion> existingVersions =
          await (select(templateVersions)
                ..where((t) => t.templateId.equals(templateId))
                ..orderBy(<OrderingTerm Function($TemplateVersionsTable)>[
                  (t) => OrderingTerm.desc(t.versionNumber),
                ]))
              .get();

      final int nextVersionNumber =
          existingVersions.isEmpty
              ? 1
              : existingVersions.first.versionNumber + 1;
      final String versionId = _idGenerator.newUuid();
      final DateTime now = DateTime.now().toUtc();

      await into(templateVersions).insert(
        TemplateVersionsCompanion.insert(
          id: versionId,
          templateId: templateId,
          versionNumber: nextVersionNumber,
          versionLabel:
              _cleanNullable(versionLabel) ?? '0.$nextVersionNumber.0-draft',
          changelog: Value<String?>(_cleanNullable(changelog)),
          isPublished: const Value<bool>(false),
          createdAt: Value<DateTime>(now),
        ),
      );

      await _insertTemplateFields(versionId, fields);

      await (update(measurementTemplates)
        ..where((t) => t.id.equals(templateId))).write(
        MeasurementTemplatesCompanion(
          revision: Value<int>(tpl.revision + 1),
          syncState: Value<String>(SyncOperationState.pending.value),
          updatedAt: Value<DateTime>(now),
        ),
      );

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(tpl.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'measurement_templates',
          entityId: templateId,
          action: 'revision',
          summary:
              'Created template revision v$nextVersionNumber for ${tpl.name}',
          createdAt: Value<DateTime>(now),
        ),
      );

      return (select(templateVersions)
        ..where((t) => t.id.equals(versionId))).getSingle();
    });
  }

  Future<void> _insertTemplateFields(
    String versionId,
    List<TemplateFieldDraft> fields,
  ) async {
    for (int i = 0; i < fields.length; i++) {
      final TemplateFieldDraft f = fields[i];
      await into(templateMeasurements).insert(
        TemplateMeasurementsCompanion.insert(
          id: _idGenerator.newUuid(),
          templateVersionId: versionId,
          sortOrder: i,
          code: f.code.trim(),
          label: f.label.trim(),
          measurementType: f.measurementType,
          measurementMethod: f.measurementMethod,
          canonicalUnit: f.canonicalUnit,
          allowedUnitsJson: Value<String>(
            jsonEncode(UnitConverter.allowedUnitsFor(f.canonicalUnit)),
          ),
          isRequired: Value<bool>(f.isRequired),
          patientPosition: Value<String?>(_cleanNullable(f.patientPosition)),
          landmarkCode: Value<String?>(_cleanNullable(f.landmarkCode)),
          instructions: Value<String?>(_cleanNullable(f.instructions)),
          validationRulesJson: Value<String>(
            jsonEncode(<String, Object?>{
              if (f.minHint != null) 'soft_min': f.minHint,
              if (f.maxHint != null) 'soft_max': f.maxHint,
            }),
          ),
        ),
      );
    }
  }

  Future<void> archiveTemplate({
    required String templateId,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    await transaction<void>(() async {
      final MeasurementTemplate tpl =
          await (select(measurementTemplates)
            ..where((t) => t.id.equals(templateId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      await (update(measurementTemplates)
        ..where((t) => t.id.equals(templateId))).write(
        MeasurementTemplatesCompanion(
          reviewStatus: Value<String>(TemplateReviewStatus.archived.value),
          revision: Value<int>(tpl.revision + 1),
          syncState: Value<String>(SyncOperationState.pending.value),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(tpl.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'measurement_templates',
          entityId: templateId,
          action: 'archive',
          summary: 'Archived template ${tpl.name}',
          createdAt: Value<DateTime>(now),
        ),
      );
    });
  }

  Stream<List<Measurement>> watchCaseMeasurements(String caseId) {
    return (select(measurements)
          ..where((t) => t.caseId.equals(caseId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($MeasurementsTable)>[
            (t) => OrderingTerm.asc(t.laterality),
            (t) => OrderingTerm.asc(t.measurementName),
          ]))
        .watch();
  }

  Stream<List<MeasurementRevision>> watchMeasurementRevisions(
    String measurementId,
  ) {
    return (select(measurementRevisions)
          ..where((t) => t.measurementId.equals(measurementId))
          ..orderBy(<OrderingTerm Function($MeasurementRevisionsTable)>[
            (t) => OrderingTerm.desc(t.changedAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  /// Saves a measurement losslessly in its canonical unit; if updating an
  /// existing record, preserves prior values in `measurement_revisions`.
  Future<Measurement> saveMeasurementAtomic(
    MeasurementEntryInput input, {
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<Measurement>(() async {
      final Case c =
          await (select(cases)
            ..where((t) => t.id.equals(input.caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();

      final double? canonicalNumeric =
          input.numericValueDisplay == null
              ? null
              : UnitConverter.convert(
                value: input.numericValueDisplay!,
                fromUnit: input.displayUnit,
                toUnit: input.canonicalUnit,
              );
      final String? cleanText = _cleanNullable(input.textValue);

      if (input.existingMeasurementId != null &&
          input.existingMeasurementId!.isNotEmpty) {
        final Measurement existing =
            await (select(measurements)..where(
              (t) => t.id.equals(input.existingMeasurementId!),
            )).getSingle();
        final int nextRevision = existing.revision + 1;

        await into(measurementRevisions).insert(
          MeasurementRevisionsCompanion.insert(
            id: _idGenerator.newUuid(),
            clinicId: c.clinicId,
            measurementId: existing.id,
            previousNumericValue: Value<double?>(existing.numericValue),
            newNumericValue: Value<double?>(canonicalNumeric),
            previousTextValue: Value<String?>(existing.textValue),
            newTextValue: Value<String?>(cleanText),
            unit: input.canonicalUnit,
            reason: Value<String?>(
              _cleanNullable(input.correctionReason) ?? 'Clinician update',
            ),
            changedBy: Value<String?>(actorId),
            changedAt: Value<DateTime>(now),
          ),
        );

        await (update(measurements)
          ..where((t) => t.id.equals(existing.id))).write(
          MeasurementsCompanion(
            numericValue: Value<double?>(canonicalNumeric),
            textValue: Value<String?>(cleanText),
            displayUnit: Value<String>(input.displayUnit),
            notes: Value<String?>(_cleanNullable(input.notes)),
            clinicianId: Value<String?>(actorId),
            measuredAt: Value<DateTime>(now),
            revision: Value<int>(nextRevision),
            syncState: Value<String>(SyncOperationState.pending.value),
            updatedAt: Value<DateTime>(now),
          ),
        );

        await into(auditLogs).insert(
          AuditLogsCompanion.insert(
            id: _idGenerator.newUuid(),
            clinicId: Value<String?>(c.clinicId),
            actorId: Value<String?>(actorId),
            entityType: 'measurements',
            entityId: existing.id,
            action: 'update',
            summary:
                'Updated ${existing.measurementName} (${existing.laterality}) for ${c.jobNumber}',
            createdAt: Value<DateTime>(now),
          ),
        );

        await into(syncOperations).insert(
          SyncOperationsCompanion.insert(
            id: _idGenerator.newUuid(),
            idempotencyKey: 'measurements:${existing.id}:update:r$nextRevision',
            entityType: 'measurements',
            entityId: existing.id,
            operationType: 'update',
            baseRevision: Value<int>(existing.revision),
            payloadJson: Value<String>(
              jsonEncode(<String, Object?>{
                'id': existing.id,
                'numeric_value': canonicalNumeric,
                'unit': input.canonicalUnit,
                'revision': nextRevision,
              }),
            ),
            syncState: Value<String>(SyncOperationState.pending.value),
            createdAt: Value<DateTime>(now),
            updatedAt: Value<DateTime>(now),
          ),
        );

        return (select(measurements)
          ..where((t) => t.id.equals(existing.id))).getSingle();
      }

      final String measurementId = _idGenerator.newUuid();
      await into(measurements).insert(
        MeasurementsCompanion.insert(
          id: measurementId,
          clinicId: c.clinicId,
          patientId: input.patientId,
          caseId: input.caseId,
          templateId: Value<String?>(_cleanNullable(input.templateId)),
          templateVersionId: Value<String?>(
            _cleanNullable(input.templateVersionId),
          ),
          measurementName: input.measurementName.trim(),
          measurementType: input.measurementType,
          numericValue: Value<double?>(canonicalNumeric),
          textValue: Value<String?>(cleanText),
          canonicalUnit: input.canonicalUnit,
          displayUnit: input.displayUnit,
          laterality: input.laterality,
          anatomicalRegion: Value<String?>(
            _cleanNullable(input.anatomicalRegion),
          ),
          anatomicalLandmark: Value<String?>(
            _cleanNullable(input.anatomicalLandmark),
          ),
          patientPosition: Value<String?>(
            _cleanNullable(input.patientPosition),
          ),
          measurementTechnique: Value<String?>(
            _cleanNullable(input.measurementTechnique),
          ),
          clinicianId: Value<String?>(actorId),
          measuredAt: Value<DateTime>(now),
          notes: Value<String?>(_cleanNullable(input.notes)),
          revision: const Value<int>(1),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(c.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'measurements',
          entityId: measurementId,
          action: 'create',
          summary:
              'Recorded ${input.measurementName} (${input.laterality}) for ${c.jobNumber}',
          createdAt: Value<DateTime>(now),
        ),
      );

      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'measurements:$measurementId:insert:r1',
          entityType: 'measurements',
          entityId: measurementId,
          operationType: 'insert',
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{
              'id': measurementId,
              'case_id': input.caseId,
              'measurement_name': input.measurementName,
              'numeric_value': canonicalNumeric,
              'unit': input.canonicalUnit,
              'laterality': input.laterality,
            }),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      return (select(measurements)
        ..where((t) => t.id.equals(measurementId))).getSingle();
    });
  }

  Stream<R> _combineLatest3<A, B, C, R>(
    Stream<A> streamA,
    Stream<B> streamB,
    Stream<C> streamC,
    R Function(A a, B b, C c) combiner,
  ) {
    return Stream<R>.multi((controller) {
      bool hasA = false;
      bool hasB = false;
      bool hasC = false;
      late A latestA;
      late B latestB;
      late C latestC;

      void emitIfReady() {
        if (hasA && hasB && hasC && !controller.isClosed) {
          controller.add(combiner(latestA, latestB, latestC));
        }
      }

      final StreamSubscription<A> subA = streamA.listen((A value) {
        latestA = value;
        hasA = true;
        emitIfReady();
      }, onError: controller.addError);

      final StreamSubscription<B> subB = streamB.listen((B value) {
        latestB = value;
        hasB = true;
        emitIfReady();
      }, onError: controller.addError);

      final StreamSubscription<C> subC = streamC.listen((C value) {
        latestC = value;
        hasC = true;
        emitIfReady();
      }, onError: controller.addError);

      controller.onCancel = () {
        unawaited(subA.cancel());
        unawaited(subB.cancel());
        unawaited(subC.cancel());
      };
    });
  }
}
