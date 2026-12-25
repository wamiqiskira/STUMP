import 'dart:async' show StreamSubscription, unawaited;
import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/constants/clinical_constants.dart';
import '../../core/services/id_generator.dart';
import '../../features/cases/data/device_library_seed.dart';
import '../../features/cases/domain/case_form_data.dart';
import '../database.dart';
import '../tables/core_tables.dart';
import '../tables/platform_tables.dart';
import 'patients_dao.dart' show PatientWorkspaceDefaults;

part 'cases_dao.g.dart';

/// Sort options for the clinical cases directory.
enum CaseSort {
  recentlyUpdated('Recently updated'),
  registrationDateDesc('Newest registered'),
  jobNumberDesc('Job number'),
  priorityDesc('Highest priority');

  const CaseSort(this.label);
  final String label;
}

/// Combined case view row including patient identity and clinician name.
class CaseListItem {
  const CaseListItem({
    required this.clinicalCase,
    required this.patient,
    this.deviceName,
    this.clinicianName,
  });

  final Case clinicalCase;
  final Patient patient;
  final String? deviceName;
  final String? clinicianName;

  String get displayDevice =>
      clinicalCase.deviceNameSnapshot ??
      deviceName ??
      DeviceDomain.values
          .firstWhere(
            (d) => d.value == clinicalCase.domain,
            orElse: () => DeviceDomain.orthotics,
          )
          .label;
}

/// Normalized offline-first DAO for Clinical Cases & Device Library (Phase 3).
@DriftAccessor(
  tables: <Type>[
    Clinics,
    Profiles,
    Patients,
    DeviceCategories,
    Devices,
    Cases,
    AuditLogs,
    SyncOperations,
  ],
)
class CasesDao extends DatabaseAccessor<AppDatabase> with _$CasesDaoMixin {
  CasesDao(super.db, {IdGenerator? idGenerator})
    : _idGenerator = idGenerator ?? IdGenerator();

  final IdGenerator _idGenerator;

  String? _cleanNullable(String? raw) {
    if (raw == null) return null;
    final String trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Idempotently seeds all 11 P&O categories and 91 devices (Part 7).
  Future<void> ensureDeviceCatalogSeeded() async {
    await transaction<void>(() async {
      for (final SeedDeviceCategory cat in DeviceLibrarySeed.categories) {
        await into(deviceCategories).insert(
          DeviceCategoriesCompanion.insert(
            id: cat.id,
            domain: cat.domain,
            anatomicalRegion: cat.anatomicalRegion,
            name: cat.name,
            code: cat.code,
            sortOrder: Value<int>(cat.sortOrder),
            syncState: const Value<String>('seeded'),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }

      for (final SeedDevice dev in DeviceLibrarySeed.devices) {
        await into(devices).insert(
          DevicesCompanion.insert(
            id: dev.id,
            categoryId: dev.categoryId,
            name: dev.name,
            code: dev.code,
            description: Value<String?>(dev.description),
            designAttributesSchemaJson: Value<String>(
              dev.designAttributesSchemaJson,
            ),
            syncState: const Value<String>('seeded'),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });
  }

  Stream<List<DeviceCategory>> watchCategories({
    String? domain,
    bool includeInactive = false,
  }) {
    final SimpleSelectStatement<$DeviceCategoriesTable, DeviceCategory> q =
        select(deviceCategories)
          ..where((t) {
            Expression<bool> expr = t.deletedAt.isNull();
            if (!includeInactive) {
              expr = expr & t.isActive.equals(true);
            }
            if (domain != null && domain.isNotEmpty) {
              expr = expr & t.domain.equals(domain);
            }
            return expr;
          })
          ..orderBy(<OrderingTerm Function($DeviceCategoriesTable)>[
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.name),
          ]);
    return q.watch();
  }

  Stream<List<Device>> watchDevices({
    String? categoryId,
    String? domain,
    String? anatomicalRegion,
    bool includeInactive = false,
  }) {
    final Stream<List<DeviceCategory>> catsStream =
        (select(deviceCategories)..where((t) => t.deletedAt.isNull())).watch();
    final Stream<List<Device>> devsStream =
        (select(devices)
              ..where((t) {
                Expression<bool> expr = t.deletedAt.isNull();
                if (!includeInactive) {
                  expr = expr & t.isActive.equals(true);
                }
                if (categoryId != null && categoryId.isNotEmpty) {
                  expr = expr & t.categoryId.equals(categoryId);
                }
                return expr;
              })
              ..orderBy(<OrderingTerm Function($DevicesTable)>[
                (t) => OrderingTerm.asc(t.name),
              ]))
            .watch();

    return _combineLatest2(catsStream, devsStream, (
      List<DeviceCategory> cats,
      List<Device> devs,
    ) {
      if ((domain == null || domain.isEmpty) &&
          (anatomicalRegion == null || anatomicalRegion.isEmpty)) {
        return devs;
      }
      final Set<String> matchingCatIds = <String>{
        for (final DeviceCategory c in cats)
          if ((domain == null || domain.isEmpty || c.domain == domain) &&
              (anatomicalRegion == null ||
                  anatomicalRegion.isEmpty ||
                  c.anatomicalRegion == anatomicalRegion))
            c.id,
      };
      return devs
          .where((Device d) => matchingCatIds.contains(d.categoryId))
          .toList();
    });
  }

  Future<Device?> getDeviceById(String deviceId) {
    return (select(devices)
      ..where((t) => t.id.equals(deviceId))).getSingleOrNull();
  }

  Future<DeviceCategory> createCustomCategory({
    required String domain,
    required String anatomicalRegion,
    required String name,
    String? code,
    String? parentId,
    String clinicId = PatientWorkspaceDefaults.defaultClinicId,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    final String cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Category name is required.');
    }
    final String id = _idGenerator.newUuid();
    final String cleanCode =
        _cleanNullable(code) ??
        cleanName
            .toUpperCase()
            .replaceAll(RegExp(r'[^A-Z0-9]+'), '-')
            .substring(0, cleanName.length.clamp(1, 12));
    final DateTime now = DateTime.now().toUtc();

    return transaction<DeviceCategory>(() async {
      await into(deviceCategories).insert(
        DeviceCategoriesCompanion.insert(
          id: id,
          clinicId: Value<String?>(clinicId),
          parentId: Value<String?>(_cleanNullable(parentId)),
          domain: domain,
          anatomicalRegion: anatomicalRegion,
          name: cleanName,
          code: cleanCode,
          sortOrder: const Value<int>(500),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'device_categories',
          entityId: id,
          action: 'create',
          summary: 'Added custom category $cleanName ($domain)',
          createdAt: Value<DateTime>(now),
        ),
      );
      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'device_categories:$id:insert:r1',
          entityType: 'device_categories',
          entityId: id,
          operationType: 'insert',
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{
              'id': id,
              'name': cleanName,
              'domain': domain,
              'anatomical_region': anatomicalRegion,
            }),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      return (select(deviceCategories)
        ..where((t) => t.id.equals(id))).getSingle();
    });
  }

  Future<Device> createCustomDevice({
    required String categoryId,
    required String name,
    String? code,
    String? description,
    Map<String, Object?>? designSchema,
    String clinicId = PatientWorkspaceDefaults.defaultClinicId,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    final String cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Device name is required.');
    }
    final String id = _idGenerator.newUuid();
    final String cleanCode =
        _cleanNullable(code) ??
        cleanName
            .toUpperCase()
            .replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
            .substring(0, cleanName.length.clamp(1, 12));
    final DateTime now = DateTime.now().toUtc();

    return transaction<Device>(() async {
      await into(devices).insert(
        DevicesCompanion.insert(
          id: id,
          clinicId: Value<String?>(clinicId),
          categoryId: categoryId,
          name: cleanName,
          code: cleanCode,
          description: Value<String?>(_cleanNullable(description)),
          designAttributesSchemaJson: Value<String>(
            jsonEncode(
              designSchema ?? const <String, Object?>{'fields': <Object?>[]},
            ),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'devices',
          entityId: id,
          action: 'create',
          summary: 'Added custom device $cleanName',
          createdAt: Value<DateTime>(now),
        ),
      );
      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'devices:$id:insert:r1',
          entityType: 'devices',
          entityId: id,
          operationType: 'insert',
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{
              'id': id,
              'category_id': categoryId,
              'name': cleanName,
            }),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      return (select(devices)..where((t) => t.id.equals(id))).getSingle();
    });
  }

  /// Updates a device definition without altering historical `cases.deviceNameSnapshot`.
  Future<Device> updateDevice({
    required String deviceId,
    required String name,
    String? description,
    bool? isActive,
    Map<String, Object?>? designSchema,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    final String cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Device name is required.');
    }

    return transaction<Device>(() async {
      final Device existing =
          await (select(devices)
            ..where((t) => t.id.equals(deviceId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final int nextRevision = existing.revision + 1;

      await (update(devices)..where((t) => t.id.equals(deviceId))).write(
        DevicesCompanion(
          name: Value<String>(cleanName),
          description: Value<String?>(_cleanNullable(description)),
          isActive: Value<bool>(isActive ?? existing.isActive),
          designAttributesSchemaJson:
              designSchema != null
                  ? Value<String>(jsonEncode(designSchema))
                  : const Value<String>.absent(),
          revision: Value<int>(nextRevision),
          syncState: Value<String>(SyncOperationState.pending.value),
          updatedAt: Value<DateTime>(now),
        ),
      );

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(existing.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'devices',
          entityId: deviceId,
          action: 'update',
          summary:
              'Updated device $cleanName (active: ${isActive ?? existing.isActive})',
          createdAt: Value<DateTime>(now),
        ),
      );

      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'devices:$deviceId:update:r$nextRevision',
          entityType: 'devices',
          entityId: deviceId,
          operationType: 'update',
          baseRevision: Value<int>(existing.revision),
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{
              'id': deviceId,
              'name': cleanName,
              'is_active': isActive ?? existing.isActive,
              'revision': nextRevision,
            }),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      return (select(devices)..where((t) => t.id.equals(deviceId))).getSingle();
    });
  }

  /// Scans ALL cases (including archived) so job numbers are never reused.
  Future<int> nextCaseSequenceForPatient(String patientId) async {
    final List<Case> existing =
        await (select(cases)
          ..where((t) => t.patientId.equals(patientId))).get();
    int maxSeq = 0;
    for (final Case c in existing) {
      final int idx = c.jobNumber.lastIndexOf('-');
      if (idx == -1 || idx + 1 >= c.jobNumber.length) continue;
      final int? parsed = int.tryParse(c.jobNumber.substring(idx + 1));
      if (parsed != null && parsed > maxSeq) {
        maxSeq = parsed;
      }
    }
    return maxSeq + 1;
  }

  Future<String> previewNextJobNumber(String patientId) async {
    final Patient patient =
        await (select(patients)
          ..where((t) => t.id.equals(patientId))).getSingle();
    final int seq = await nextCaseSequenceForPatient(patientId);
    return _idGenerator.formatJobNumber(
      patientNumber: patient.patientNumber,
      caseSequence: seq,
    );
  }

  Stream<List<CaseListItem>> watchCases({
    String query = '',
    String? domainFilter,
    String? statusFilter,
    String? priorityFilter,
    CaseSort sort = CaseSort.recentlyUpdated,
  }) {
    final Stream<List<Case>> casesStream =
        (select(cases)..where((t) => t.deletedAt.isNull())).watch();
    final Stream<List<Patient>> patientsStream = (select(patients)).watch();
    final Stream<List<Profile>> profilesStream = (select(profiles)).watch();

    final String q = query.trim().toLowerCase();

    return _combineLatest3(casesStream, patientsStream, profilesStream, (
      List<Case> activeCases,
      List<Patient> allPatients,
      List<Profile> allProfiles,
    ) {
      final Map<String, Patient> patientMap = <String, Patient>{
        for (final Patient p in allPatients) p.id: p,
      };
      final Map<String, String> clinicianNames = <String, String>{
        for (final Profile pr in allProfiles) pr.id: pr.fullName,
      };

      final List<CaseListItem> items = <CaseListItem>[];
      for (final Case c in activeCases) {
        final Patient? p = patientMap[c.patientId];
        if (p == null) continue;

        if (domainFilter != null &&
            domainFilter.isNotEmpty &&
            c.domain != domainFilter) {
          continue;
        }
        if (statusFilter != null &&
            statusFilter.isNotEmpty &&
            c.status != statusFilter) {
          continue;
        }
        if (priorityFilter != null &&
            priorityFilter.isNotEmpty &&
            c.priority != priorityFilter) {
          continue;
        }
        if (q.isNotEmpty) {
          final bool hit =
              c.jobNumber.toLowerCase().contains(q) ||
              p.fullName.toLowerCase().contains(q) ||
              p.patientNumber.toLowerCase().contains(q) ||
              (c.deviceNameSnapshot?.toLowerCase().contains(q) ?? false) ||
              (c.diagnosis?.toLowerCase().contains(q) ?? false);
          if (!hit) continue;
        }

        items.add(
          CaseListItem(
            clinicalCase: c,
            patient: p,
            deviceName: c.deviceNameSnapshot,
            clinicianName:
                c.clinicianId != null ? clinicianNames[c.clinicianId!] : null,
          ),
        );
      }

      int priorityRank(String p) => switch (p) {
        'emergency' => 3,
        'urgent' => 2,
        _ => 1,
      };

      items.sort((CaseListItem a, CaseListItem b) {
        return switch (sort) {
          CaseSort.recentlyUpdated => b.clinicalCase.updatedAt.compareTo(
            a.clinicalCase.updatedAt,
          ),
          CaseSort.registrationDateDesc => b.clinicalCase.registrationDate
              .compareTo(a.clinicalCase.registrationDate),
          CaseSort.jobNumberDesc => b.clinicalCase.jobNumber.compareTo(
            a.clinicalCase.jobNumber,
          ),
          CaseSort.priorityDesc => priorityRank(
            b.clinicalCase.priority,
          ).compareTo(priorityRank(a.clinicalCase.priority)),
        };
      });

      return items;
    });
  }

  Stream<CaseListItem?> watchCaseById(String caseId) {
    final Stream<Case?> caseStream =
        (select(cases)..where(
          (t) => t.id.equals(caseId) & t.deletedAt.isNull(),
        )).watchSingleOrNull();
    final Stream<List<Patient>> patientsStream = (select(patients)).watch();
    final Stream<List<Profile>> profilesStream = (select(profiles)).watch();

    return _combineLatest3(caseStream, patientsStream, profilesStream, (
      Case? c,
      List<Patient> allPatients,
      List<Profile> allProfiles,
    ) {
      if (c == null) return null;
      Patient? patient;
      for (final Patient p in allPatients) {
        if (p.id == c.patientId) {
          patient = p;
          break;
        }
      }
      if (patient == null) return null;
      String? clinicianName;
      if (c.clinicianId != null) {
        for (final Profile pr in allProfiles) {
          if (pr.id == c.clinicianId) {
            clinicianName = pr.fullName;
            break;
          }
        }
      }
      return CaseListItem(
        clinicalCase: c,
        patient: patient,
        deviceName: c.deviceNameSnapshot,
        clinicianName: clinicianName,
      );
    });
  }

  Future<Case?> getCaseById(String caseId) {
    return (select(cases)..where(
      (t) => t.id.equals(caseId) & t.deletedAt.isNull(),
    )).getSingleOrNull();
  }

  /// Append-only status & audit history for a clinical case.
  Stream<List<AuditLog>> watchCaseHistory(String caseId) {
    return (select(auditLogs)
          ..where(
            (t) => t.entityType.equals('cases') & t.entityId.equals(caseId),
          )
          ..orderBy(<OrderingTerm Function($AuditLogsTable)>[
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  /// Creates a clinical case atomically with non-reusable `PO-YYYY-NNNNNN-NN` job number.
  Future<Case> createCaseAtomic(
    CaseFormData data, {
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<Case>(() async {
      final Patient patient =
          await (select(patients)..where(
            (t) => t.id.equals(data.patientId) & t.deletedAt.isNull(),
          )).getSingle();

      final DateTime now = DateTime.now().toUtc();
      final DateTime regDate = (data.registrationDate ?? now).toUtc();
      final int seq = await nextCaseSequenceForPatient(patient.id);
      final String jobNumber = _idGenerator.formatJobNumber(
        patientNumber: patient.patientNumber,
        caseSequence: seq,
      );
      final String caseId = _idGenerator.newUuid();

      String? snapshotName = _cleanNullable(data.deviceNameSnapshot);
      if (data.deviceId != null && data.deviceId!.isNotEmpty) {
        final Device? device =
            await (select(devices)
              ..where((t) => t.id.equals(data.deviceId!))).getSingleOrNull();
        snapshotName ??= device?.name;
      }

      final Map<String, String> cleanedDesign = <String, String>{
        for (final MapEntry<String, String> e in data.designAttributes.entries)
          if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
      };

      await into(cases).insert(
        CasesCompanion.insert(
          id: caseId,
          clinicId: patient.clinicId,
          patientId: patient.id,
          jobNumber: jobNumber,
          registrationDate: Value<DateTime>(regDate),
          domain: data.domain,
          anatomicalRegion: data.anatomicalRegion,
          deviceId: Value<String?>(_cleanNullable(data.deviceId)),
          deviceNameSnapshot: Value<String?>(snapshotName),
          designJson: Value<String>(jsonEncode(cleanedDesign)),
          laterality: data.laterality,
          diagnosis: Value<String?>(_cleanNullable(data.diagnosis)),
          referralInfo: Value<String?>(_cleanNullable(data.referralInfo)),
          clinicianId: Value<String?>(
            _cleanNullable(data.clinicianId) ?? actorId,
          ),
          technicianId: Value<String?>(_cleanNullable(data.technicianId)),
          priority: Value<String>(data.priority),
          status: Value<String>(CaseStatus.registered.value),
          notes: Value<String?>(_cleanNullable(data.notes)),
          revision: const Value<int>(1),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(patient.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'cases',
          entityId: caseId,
          action: 'create',
          summary:
              'Created case $jobNumber (${snapshotName ?? data.domain}) — status: Registered',
          diffJson: Value<String?>(
            jsonEncode(<String, Object?>{
              'job_number': jobNumber,
              'patient_id': patient.id,
              'domain': data.domain,
              'device_name_snapshot': snapshotName,
              'status': CaseStatus.registered.value,
            }),
          ),
          createdAt: Value<DateTime>(now),
        ),
      );

      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'cases:$caseId:insert:r1',
          entityType: 'cases',
          entityId: caseId,
          operationType: 'insert',
          baseRevision: const Value<int>(0),
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{
              'id': caseId,
              'job_number': jobNumber,
              'patient_id': patient.id,
              'revision': 1,
            }),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      return (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
    });
  }

  /// Updates case details while preserving `id`, `jobNumber`, and status history.
  Future<Case> updateCaseAtomic({
    required String caseId,
    required CaseFormData data,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<Case>(() async {
      final Case existing =
          await (select(cases)..where(
            (t) => t.id.equals(caseId) & t.deletedAt.isNull(),
          )).getSingle();

      final DateTime now = DateTime.now().toUtc();
      final int nextRevision = existing.revision + 1;

      String? snapshotName = _cleanNullable(data.deviceNameSnapshot);
      if (data.deviceId != null && data.deviceId!.isNotEmpty) {
        if (data.deviceId != existing.deviceId || snapshotName == null) {
          final Device? device =
              await (select(devices)
                ..where((t) => t.id.equals(data.deviceId!))).getSingleOrNull();
          snapshotName ??= device?.name ?? existing.deviceNameSnapshot;
        }
      }

      final Map<String, String> cleanedDesign = <String, String>{
        for (final MapEntry<String, String> e in data.designAttributes.entries)
          if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
      };

      await (update(cases)..where((t) => t.id.equals(caseId))).write(
        CasesCompanion(
          domain: Value<String>(data.domain),
          anatomicalRegion: Value<String>(data.anatomicalRegion),
          deviceId: Value<String?>(_cleanNullable(data.deviceId)),
          deviceNameSnapshot: Value<String?>(snapshotName),
          designJson: Value<String>(jsonEncode(cleanedDesign)),
          laterality: Value<String>(data.laterality),
          diagnosis: Value<String?>(_cleanNullable(data.diagnosis)),
          referralInfo: Value<String?>(_cleanNullable(data.referralInfo)),
          clinicianId: Value<String?>(
            _cleanNullable(data.clinicianId) ?? existing.clinicianId,
          ),
          technicianId: Value<String?>(_cleanNullable(data.technicianId)),
          priority: Value<String>(data.priority),
          notes: Value<String?>(_cleanNullable(data.notes)),
          revision: Value<int>(nextRevision),
          syncState: Value<String>(SyncOperationState.pending.value),
          updatedAt: Value<DateTime>(now),
        ),
      );

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(existing.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'cases',
          entityId: caseId,
          action: 'update',
          summary: 'Updated case details for ${existing.jobNumber}',
          createdAt: Value<DateTime>(now),
        ),
      );

      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'cases:$caseId:update:r$nextRevision',
          entityType: 'cases',
          entityId: caseId,
          operationType: 'update',
          baseRevision: Value<int>(existing.revision),
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{
              'id': caseId,
              'revision': nextRevision,
            }),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      return (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
    });
  }

  /// Appends an immutable status transition entry; never deletes prior history.
  Future<Case> transitionCaseStatus({
    required String caseId,
    required CaseStatus newStatus,
    String? notes,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<Case>(() async {
      final Case existing =
          await (select(cases)..where(
            (t) => t.id.equals(caseId) & t.deletedAt.isNull(),
          )).getSingle();

      final CaseStatus previousStatus = CaseStatus.fromValue(existing.status);
      final DateTime now = DateTime.now().toUtc();
      final int nextRevision = existing.revision + 1;
      final String? cleanNotes = _cleanNullable(notes);

      await (update(cases)..where((t) => t.id.equals(caseId))).write(
        CasesCompanion(
          status: Value<String>(newStatus.value),
          revision: Value<int>(nextRevision),
          syncState: Value<String>(SyncOperationState.pending.value),
          updatedAt: Value<DateTime>(now),
        ),
      );

      final String summary =
          cleanNotes == null
              ? 'Status changed: ${previousStatus.label} → ${newStatus.label}'
              : 'Status changed: ${previousStatus.label} → ${newStatus.label} ($cleanNotes)';

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(existing.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'cases',
          entityId: caseId,
          action: 'status_change',
          summary: summary,
          diffJson: Value<String?>(
            jsonEncode(<String, Object?>{
              'from': previousStatus.value,
              'to': newStatus.value,
              'notes': cleanNotes,
            }),
          ),
          createdAt: Value<DateTime>(now),
        ),
      );

      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'cases:$caseId:status:r$nextRevision',
          entityType: 'cases',
          entityId: caseId,
          operationType: 'update',
          baseRevision: Value<int>(existing.revision),
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{
              'id': caseId,
              'status': newStatus.value,
              'revision': nextRevision,
            }),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      return (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
    });
  }

  Stream<R> _combineLatest2<A, B, R>(
    Stream<A> streamA,
    Stream<B> streamB,
    R Function(A a, B b) combiner,
  ) {
    return Stream<R>.multi((controller) {
      bool hasA = false;
      bool hasB = false;
      late A latestA;
      late B latestB;

      void emitIfReady() {
        if (hasA && hasB && !controller.isClosed) {
          controller.add(combiner(latestA, latestB));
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

      controller.onCancel = () {
        unawaited(subA.cancel());
        unawaited(subB.cancel());
      };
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
