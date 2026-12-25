import 'dart:async' show StreamSubscription, unawaited;
import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/constants/clinical_constants.dart';
import '../../core/services/id_generator.dart';
import '../../features/patients/domain/patient_form_data.dart';
import '../database.dart';
import '../tables/clinical_tables.dart';
import '../tables/core_tables.dart';
import '../tables/platform_tables.dart';
import '../tables/workflow_tables.dart';

part 'patients_dao.g.dart';

/// Default local clinic & clinician seeded offline before Phase 8 auth.
class PatientWorkspaceDefaults {
  PatientWorkspaceDefaults._();

  static const String defaultClinicId = 'local-default-clinic';
  static const String defaultClinicCode = 'LOCAL-CLINIC';
  static const String defaultClinicName = 'Local P&O Clinic';
  static const String defaultClinicianId = 'local-default-clinician';
  static const String defaultClinicianEmail = 'clinician@local.device';
  static const String defaultClinicianName = 'Local Clinician';
}

/// Filter options for the patient directory.
enum PatientFilter {
  all('All'),
  activeCases('Active cases'),
  incompleteProfile('Incomplete'),
  allergiesNoted('Allergies'),
  missingDataConsent('No data consent');

  const PatientFilter(this.label);
  final String label;
}

/// Sort options for the patient directory.
enum PatientSort {
  recentlyAccessed('Recently accessed'),
  recentlyRegistered('Recently registered'),
  nameAsc('Name (A–Z)'),
  patientNumberDesc('Patient ID (newest)');

  const PatientSort(this.label);
  final String label;
}

/// Patient directory row combining master record, case counts, and consent state.
class PatientListItem {
  const PatientListItem({
    required this.patient,
    required this.activeCaseCount,
    required this.totalCaseCount,
    required this.hasDataConsent,
  });

  final Patient patient;
  final int activeCaseCount;
  final int totalCaseCount;
  final bool hasDataConsent;

  bool get isIncomplete =>
      patient.dateOfBirth == null ||
      (patient.mobileNumber == null || patient.mobileNumber!.trim().isEmpty);

  bool get hasAllergies =>
      patient.allergies != null && patient.allergies!.trim().isNotEmpty;
}

/// Normalized offline-first data access object for Patient Management (Phase 2).
@DriftAccessor(
  tables: <Type>[
    Clinics,
    Profiles,
    Patients,
    PatientConsents,
    Cases,
    Measurements,
    ClinicalHistories,
    Photographs,
    Documents,
    FabricationRecords,
    FittingRecords,
    DeliveryRecords,
    FollowUps,
    AuditLogs,
    SyncOperations,
  ],
)
class PatientsDao extends DatabaseAccessor<AppDatabase>
    with _$PatientsDaoMixin {
  PatientsDao(super.db, {IdGenerator? idGenerator})
    : _idGenerator = idGenerator ?? IdGenerator();

  final IdGenerator _idGenerator;

  String? _cleanNullable(String? raw) {
    if (raw == null) return null;
    final String trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Idempotently seeds a local clinic and clinician profile so strict FK
  /// constraints work completely offline prior to Phase 8 authentication.
  Future<void> ensureDefaultWorkspace() async {
    await into(clinics).insert(
      ClinicsCompanion.insert(
        id: PatientWorkspaceDefaults.defaultClinicId,
        code: PatientWorkspaceDefaults.defaultClinicCode,
        name: PatientWorkspaceDefaults.defaultClinicName,
      ),
      mode: InsertMode.insertOrIgnore,
    );

    await into(profiles).insert(
      ProfilesCompanion.insert(
        id: PatientWorkspaceDefaults.defaultClinicianId,
        email: PatientWorkspaceDefaults.defaultClinicianEmail,
        fullName: PatientWorkspaceDefaults.defaultClinicianName,
        defaultRole: const Value<String>('prosthetist'),
      ),
      mode: InsertMode.insertOrIgnore,
    );
  }

  /// Computes the next sequential integer for `PO-YYYY-NNNNNN` across ALL rows
  /// (including soft-deleted patients) so patient numbers are never reused.
  Future<int> nextPatientSequence(String clinicId, int year) async {
    final String prefix = 'PO-$year-';
    final List<Patient> rows =
        await (select(patients)..where(
          (t) => t.clinicId.equals(clinicId) & t.patientNumber.like('$prefix%'),
        )).get();

    int maxSeq = 0;
    for (final Patient p in rows) {
      if (p.patientNumber.length <= prefix.length) continue;
      final String suffix = p.patientNumber.substring(prefix.length);
      final int? parsed = int.tryParse(suffix);
      if (parsed != null && parsed > maxSeq) {
        maxSeq = parsed;
      }
    }
    return maxSeq + 1;
  }

  /// Previews the next patient number that will be assigned on registration.
  Future<String> previewNextPatientNumber({
    String clinicId = PatientWorkspaceDefaults.defaultClinicId,
    DateTime? registrationDate,
  }) async {
    final int year = (registrationDate ?? DateTime.now()).year;
    final int seq = await nextPatientSequence(clinicId, year);
    return _idGenerator.formatPatientNumber(year: year, sequence: seq);
  }

  /// Watches filtered and sorted patient directory rows reactively.
  Stream<List<PatientListItem>> watchPatients({
    String query = '',
    PatientFilter filter = PatientFilter.all,
    PatientSort sort = PatientSort.recentlyAccessed,
  }) {
    final Stream<List<Patient>> patientsStream =
        (select(patients)..where((t) => t.deletedAt.isNull())).watch();
    final Stream<List<Case>> casesStream =
        (select(cases)..where((t) => t.deletedAt.isNull())).watch();
    final Stream<List<PatientConsent>> consentsStream =
        (select(patientConsents)).watch();

    final String normalizedQuery = query.trim().toLowerCase();

    return _combineLatest3(patientsStream, casesStream, consentsStream, (
      List<Patient> activePatients,
      List<Case> activeCases,
      List<PatientConsent> allConsents,
    ) {
      final Map<String, int> totalCasesByPatient = <String, int>{};
      final Map<String, int> activeCasesByPatient = <String, int>{};
      final Map<String, List<String>> jobNumbersByPatient =
          <String, List<String>>{};

      for (final Case c in activeCases) {
        totalCasesByPatient[c.patientId] =
            (totalCasesByPatient[c.patientId] ?? 0) + 1;
        if (!CaseStatus.completedValues.contains(c.status)) {
          activeCasesByPatient[c.patientId] =
              (activeCasesByPatient[c.patientId] ?? 0) + 1;
        }
        jobNumbersByPatient
            .putIfAbsent(c.patientId, () => <String>[])
            .add(c.jobNumber.toLowerCase());
      }

      final Set<String> dataConsentedPatients = <String>{};
      for (final PatientConsent consent in allConsents) {
        if (consent.consentType == ConsentType.dataProcessing.value &&
            consent.granted &&
            consent.revokedAt == null) {
          dataConsentedPatients.add(consent.patientId);
        }
      }

      final List<PatientListItem> items = <PatientListItem>[];
      for (final Patient p in activePatients) {
        final PatientListItem item = PatientListItem(
          patient: p,
          activeCaseCount: activeCasesByPatient[p.id] ?? 0,
          totalCaseCount: totalCasesByPatient[p.id] ?? 0,
          hasDataConsent: dataConsentedPatients.contains(p.id),
        );

        if (normalizedQuery.isNotEmpty) {
          final bool matchesName = p.fullName.toLowerCase().contains(
            normalizedQuery,
          );
          final bool matchesNumber = p.patientNumber.toLowerCase().contains(
            normalizedQuery,
          );
          final bool matchesMobile =
              p.mobileNumber?.toLowerCase().contains(normalizedQuery) ?? false;
          final bool matchesAltPhone =
              p.altPhone?.toLowerCase().contains(normalizedQuery) ?? false;
          final bool matchesJob = (jobNumbersByPatient[p.id] ??
                  const <String>[])
              .any((String job) => job.contains(normalizedQuery));
          if (!matchesName &&
              !matchesNumber &&
              !matchesMobile &&
              !matchesAltPhone &&
              !matchesJob) {
            continue;
          }
        }

        final bool passesFilter = switch (filter) {
          PatientFilter.all => true,
          PatientFilter.activeCases => item.activeCaseCount > 0,
          PatientFilter.incompleteProfile => item.isIncomplete,
          PatientFilter.allergiesNoted => item.hasAllergies,
          PatientFilter.missingDataConsent => !item.hasDataConsent,
        };
        if (!passesFilter) continue;

        items.add(item);
      }

      items.sort((PatientListItem a, PatientListItem b) {
        return switch (sort) {
          PatientSort.recentlyAccessed => (b.patient.lastAccessedAt ??
                  b.patient.updatedAt)
              .compareTo(a.patient.lastAccessedAt ?? a.patient.updatedAt),
          PatientSort.recentlyRegistered => b.patient.registrationDate
              .compareTo(a.patient.registrationDate),
          PatientSort.nameAsc => a.patient.fullName.toLowerCase().compareTo(
            b.patient.fullName.toLowerCase(),
          ),
          PatientSort.patientNumberDesc => b.patient.patientNumber.compareTo(
            a.patient.patientNumber,
          ),
        };
      });

      return items;
    });
  }

  Stream<Patient?> watchPatientById(String patientId) {
    return (select(patients)..where(
      (t) => t.id.equals(patientId) & t.deletedAt.isNull(),
    )).watchSingleOrNull();
  }

  Future<Patient?> getPatientById(String patientId) {
    return (select(patients)..where(
      (t) => t.id.equals(patientId) & t.deletedAt.isNull(),
    )).getSingleOrNull();
  }

  Stream<List<PatientConsent>> watchPatientConsents(String patientId) {
    return (select(patientConsents)
          ..where((t) => t.patientId.equals(patientId))
          ..orderBy(<OrderingTerm Function($PatientConsentsTable)>[
            (t) => OrderingTerm.asc(t.consentType),
          ]))
        .watch();
  }

  Future<List<PatientConsent>> getPatientConsents(String patientId) {
    return (select(patientConsents)
          ..where((t) => t.patientId.equals(patientId))
          ..orderBy(<OrderingTerm Function($PatientConsentsTable)>[
            (t) => OrderingTerm.asc(t.consentType),
          ]))
        .get();
  }

  Stream<List<Case>> watchPatientCases(String patientId) {
    return (select(cases)
          ..where((t) => t.patientId.equals(patientId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($CasesTable)>[
            (t) => OrderingTerm.desc(t.registrationDate),
          ]))
        .watch();
  }

  Stream<List<Measurement>> watchPatientMeasurements(String patientId) {
    return (select(measurements)
          ..where((t) => t.patientId.equals(patientId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($MeasurementsTable)>[
            (t) => OrderingTerm.desc(t.measuredAt),
          ]))
        .watch();
  }

  Stream<List<ClinicalHistory>> watchPatientHistories(String patientId) {
    return (select(clinicalHistories)
          ..where((t) => t.patientId.equals(patientId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($ClinicalHistoriesTable)>[
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  Stream<List<Photograph>> watchPatientPhotographs(String patientId) {
    return (select(photographs)
          ..where((t) => t.patientId.equals(patientId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($PhotographsTable)>[
            (t) => OrderingTerm.desc(t.capturedAt),
          ]))
        .watch();
  }

  Stream<List<Document>> watchPatientDocuments(String patientId) {
    return (select(documents)
          ..where((t) => t.patientId.equals(patientId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($DocumentsTable)>[
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  Stream<List<FollowUp>> watchPatientFollowUps(String patientId) {
    return (select(followUps)
          ..where((t) => t.patientId.equals(patientId) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($FollowUpsTable)>[
            (t) => OrderingTerm.desc(t.scheduledDate),
          ]))
        .watch();
  }

  Stream<List<AuditLog>> watchPatientAuditLogs(String patientId) {
    return (select(auditLogs)
          ..where(
            (t) =>
                t.entityType.equals('patients') & t.entityId.equals(patientId),
          )
          ..orderBy(<OrderingTerm Function($AuditLogsTable)>[
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  Future<List<Profile>> listActiveClinicians() {
    return (select(profiles)
          ..where((t) => t.isActive.equals(true) & t.deletedAt.isNull())
          ..orderBy(<OrderingTerm Function($ProfilesTable)>[
            (t) => OrderingTerm.asc(t.fullName),
          ]))
        .get();
  }

  Future<Clinic?> getClinicById(String clinicId) {
    return (select(clinics)
      ..where((t) => t.id.equals(clinicId))).getSingleOrNull();
  }

  /// Creates a patient, granular consents, audit log, and sync outbox entry
  /// inside a single atomic local SQLite transaction.
  Future<Patient> createPatientAtomic(
    PatientFormData data, {
    String clinicId = PatientWorkspaceDefaults.defaultClinicId,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    final String fullName = data.fullName.trim();
    if (fullName.isEmpty) {
      throw ArgumentError('Patient full name is required.');
    }

    return transaction<Patient>(() async {
      if (clinicId == PatientWorkspaceDefaults.defaultClinicId) {
        await ensureDefaultWorkspace();
      }

      final DateTime now = DateTime.now().toUtc();
      final DateTime regDate = (data.registrationDate ?? now).toUtc();
      final int seq = await nextPatientSequence(clinicId, regDate.year);
      final String patientId = _idGenerator.newUuid();
      final String patientNumber = _idGenerator.formatPatientNumber(
        year: regDate.year,
        sequence: seq,
      );

      final String? assignedClinician =
          _cleanNullable(data.assignedClinicianId) ?? actorId;

      final PatientsCompanion companion = PatientsCompanion.insert(
        id: patientId,
        clinicId: clinicId,
        patientNumber: patientNumber,
        fullName: fullName,
        dateOfBirth: Value<DateTime?>(data.dateOfBirth?.toUtc()),
        sex: Value<String?>(_cleanNullable(data.sex)),
        mobileNumber: Value<String?>(_cleanNullable(data.mobileNumber)),
        altPhone: Value<String?>(_cleanNullable(data.altPhone)),
        email: Value<String?>(_cleanNullable(data.email)),
        address: Value<String?>(_cleanNullable(data.address)),
        emergencyContact: Value<String?>(_cleanNullable(data.emergencyContact)),
        heightCm: Value<double?>(data.heightCm),
        weightKg: Value<double?>(data.weightKg),
        dominantHand: Value<String?>(_cleanNullable(data.dominantHand)),
        occupation: Value<String?>(_cleanNullable(data.occupation)),
        medicalHistory: Value<String?>(_cleanNullable(data.medicalHistory)),
        surgicalHistory: Value<String?>(_cleanNullable(data.surgicalHistory)),
        existingDevices: Value<String?>(_cleanNullable(data.existingDevices)),
        allergies: Value<String?>(_cleanNullable(data.allergies)),
        registrationDate: Value<DateTime>(regDate),
        referringClinician: Value<String?>(
          _cleanNullable(data.referringClinician),
        ),
        referralHospital: Value<String?>(_cleanNullable(data.referralHospital)),
        assignedClinicianId: Value<String?>(assignedClinician),
        lastAccessedAt: Value<DateTime?>(now),
        revision: const Value<int>(1),
        syncState: Value<String>(SyncOperationState.pending.value),
        createdAt: Value<DateTime>(now),
        updatedAt: Value<DateTime>(now),
      );

      await into(patients).insert(companion);

      final Map<ConsentType, bool> consentSelections = <ConsentType, bool>{
        ConsentType.dataProcessing: data.dataProcessingConsent,
        ConsentType.photography: data.photographyConsent,
        ConsentType.aiProcessing: data.aiProcessingConsent,
      };
      for (final MapEntry<ConsentType, bool> entry
          in consentSelections.entries) {
        await into(patientConsents).insert(
          PatientConsentsCompanion.insert(
            id: _idGenerator.newUuid(),
            clinicId: clinicId,
            patientId: patientId,
            consentType: entry.key.value,
            granted: entry.value,
            grantedAt: Value<DateTime?>(entry.value ? now : null),
            revokedAt: const Value<DateTime?>(null),
            recordedBy: Value<String?>(actorId),
            revision: const Value<int>(1),
            syncState: Value<String>(SyncOperationState.pending.value),
            createdAt: Value<DateTime>(now),
            updatedAt: Value<DateTime>(now),
          ),
        );
      }

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'patients',
          entityId: patientId,
          action: 'create',
          summary: 'Registered patient $fullName ($patientNumber)',
          diffJson: Value<String?>(
            jsonEncode(<String, Object?>{
              'patient_number': patientNumber,
              'full_name': fullName,
              'data_processing_consent': data.dataProcessingConsent,
              'photography_consent': data.photographyConsent,
              'ai_processing_consent': data.aiProcessingConsent,
            }),
          ),
          createdAt: Value<DateTime>(now),
        ),
      );

      final String opId = _idGenerator.newUuid();
      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: opId,
          idempotencyKey: 'patients:$patientId:insert:r1',
          entityType: 'patients',
          entityId: patientId,
          operationType: 'insert',
          baseRevision: const Value<int>(0),
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{
              'id': patientId,
              'clinic_id': clinicId,
              'patient_number': patientNumber,
              'full_name': fullName,
              'revision': 1,
            }),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      return (select(patients)
        ..where((t) => t.id.equals(patientId))).getSingle();
    });
  }

  /// Updates an existing patient atomically, preserving `id` & `patientNumber`,
  /// bumping `revision`, recording a diff audit log, and queueing sync.
  Future<Patient> updatePatientAtomic({
    required String patientId,
    required PatientFormData data,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    final String fullName = data.fullName.trim();
    if (fullName.isEmpty) {
      throw ArgumentError('Patient full name is required.');
    }

    return transaction<Patient>(() async {
      final Patient existing =
          await (select(patients)..where(
            (t) => t.id.equals(patientId) & t.deletedAt.isNull(),
          )).getSingle();

      final DateTime now = DateTime.now().toUtc();
      final int nextRevision = existing.revision + 1;

      final String? sex = _cleanNullable(data.sex);
      final String? mobile = _cleanNullable(data.mobileNumber);
      final String? altPhone = _cleanNullable(data.altPhone);
      final String? email = _cleanNullable(data.email);
      final String? address = _cleanNullable(data.address);
      final String? emergency = _cleanNullable(data.emergencyContact);
      final String? dominantHand = _cleanNullable(data.dominantHand);
      final String? occupation = _cleanNullable(data.occupation);
      final String? medical = _cleanNullable(data.medicalHistory);
      final String? surgical = _cleanNullable(data.surgicalHistory);
      final String? existingDevices = _cleanNullable(data.existingDevices);
      final String? allergies = _cleanNullable(data.allergies);
      final String? referring = _cleanNullable(data.referringClinician);
      final String? hospital = _cleanNullable(data.referralHospital);
      final String? assigned =
          _cleanNullable(data.assignedClinicianId) ??
          existing.assignedClinicianId;
      final DateTime? dob = data.dateOfBirth?.toUtc();

      final List<String> changedFields = <String>[];
      final Map<String, Object?> diff = <String, Object?>{};

      void track(String label, String key, Object? before, Object? after) {
        if (before != after) {
          changedFields.add(label);
          diff[key] = <String, Object?>{
            'before': before is DateTime ? before.toIso8601String() : before,
            'after': after is DateTime ? after.toIso8601String() : after,
          };
        }
      }

      track('name', 'full_name', existing.fullName, fullName);
      track('date of birth', 'date_of_birth', existing.dateOfBirth, dob);
      track('sex', 'sex', existing.sex, sex);
      track('mobile', 'mobile_number', existing.mobileNumber, mobile);
      track('alt phone', 'alt_phone', existing.altPhone, altPhone);
      track('email', 'email', existing.email, email);
      track('address', 'address', existing.address, address);
      track(
        'emergency contact',
        'emergency_contact',
        existing.emergencyContact,
        emergency,
      );
      track('height', 'height_cm', existing.heightCm, data.heightCm);
      track('weight', 'weight_kg', existing.weightKg, data.weightKg);
      track(
        'dominant hand',
        'dominant_hand',
        existing.dominantHand,
        dominantHand,
      );
      track('occupation', 'occupation', existing.occupation, occupation);
      track(
        'medical history',
        'medical_history',
        existing.medicalHistory,
        medical,
      );
      track(
        'surgical history',
        'surgical_history',
        existing.surgicalHistory,
        surgical,
      );
      track(
        'existing devices',
        'existing_devices',
        existing.existingDevices,
        existingDevices,
      );
      track('allergies', 'allergies', existing.allergies, allergies);
      track(
        'referring clinician',
        'referring_clinician',
        existing.referringClinician,
        referring,
      );
      track(
        'referral hospital',
        'referral_hospital',
        existing.referralHospital,
        hospital,
      );
      track(
        'assigned clinician',
        'assigned_clinician_id',
        existing.assignedClinicianId,
        assigned,
      );

      await (update(patients)..where((t) => t.id.equals(patientId))).write(
        PatientsCompanion(
          fullName: Value<String>(fullName),
          dateOfBirth: Value<DateTime?>(dob),
          sex: Value<String?>(sex),
          mobileNumber: Value<String?>(mobile),
          altPhone: Value<String?>(altPhone),
          email: Value<String?>(email),
          address: Value<String?>(address),
          emergencyContact: Value<String?>(emergency),
          heightCm: Value<double?>(data.heightCm),
          weightKg: Value<double?>(data.weightKg),
          dominantHand: Value<String?>(dominantHand),
          occupation: Value<String?>(occupation),
          medicalHistory: Value<String?>(medical),
          surgicalHistory: Value<String?>(surgical),
          existingDevices: Value<String?>(existingDevices),
          allergies: Value<String?>(allergies),
          referringClinician: Value<String?>(referring),
          referralHospital: Value<String?>(hospital),
          assignedClinicianId: Value<String?>(assigned),
          revision: Value<int>(nextRevision),
          syncState: Value<String>(SyncOperationState.pending.value),
          updatedAt: Value<DateTime>(now),
        ),
      );

      final Map<ConsentType, bool> desiredConsents = <ConsentType, bool>{
        ConsentType.dataProcessing: data.dataProcessingConsent,
        ConsentType.photography: data.photographyConsent,
        ConsentType.aiProcessing: data.aiProcessingConsent,
      };
      final List<PatientConsent> existingConsents =
          await (select(patientConsents)
            ..where((t) => t.patientId.equals(patientId))).get();
      final Map<String, PatientConsent> byType = <String, PatientConsent>{
        for (final PatientConsent c in existingConsents) c.consentType: c,
      };

      for (final MapEntry<ConsentType, bool> entry in desiredConsents.entries) {
        final PatientConsent? current = byType[entry.key.value];
        if (current == null) {
          await into(patientConsents).insert(
            PatientConsentsCompanion.insert(
              id: _idGenerator.newUuid(),
              clinicId: existing.clinicId,
              patientId: patientId,
              consentType: entry.key.value,
              granted: entry.value,
              grantedAt: Value<DateTime?>(entry.value ? now : null),
              recordedBy: Value<String?>(actorId),
              revision: const Value<int>(1),
              syncState: Value<String>(SyncOperationState.pending.value),
              createdAt: Value<DateTime>(now),
              updatedAt: Value<DateTime>(now),
            ),
          );
          changedFields.add(entry.key.label.toLowerCase());
        } else if (current.granted != entry.value) {
          await (update(patientConsents)
            ..where((t) => t.id.equals(current.id))).write(
            PatientConsentsCompanion(
              granted: Value<bool>(entry.value),
              grantedAt: Value<DateTime?>(
                entry.value ? now : current.grantedAt,
              ),
              revokedAt: Value<DateTime?>(entry.value ? null : now),
              recordedBy: Value<String?>(actorId),
              revision: Value<int>(current.revision + 1),
              syncState: Value<String>(SyncOperationState.pending.value),
              updatedAt: Value<DateTime>(now),
            ),
          );
          changedFields.add(entry.key.label.toLowerCase());
          diff[entry.key.value] = <String, Object?>{
            'before': current.granted,
            'after': entry.value,
          };
        }
      }

      final String summary =
          changedFields.isEmpty
              ? 'Reviewed patient record ${existing.patientNumber} (no field changes)'
              : 'Updated ${changedFields.join(', ')}';

      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(existing.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'patients',
          entityId: patientId,
          action: 'update',
          summary: summary,
          diffJson: Value<String?>(jsonEncode(diff)),
          createdAt: Value<DateTime>(now),
        ),
      );

      final String opId = _idGenerator.newUuid();
      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: opId,
          idempotencyKey: 'patients:$patientId:update:r$nextRevision',
          entityType: 'patients',
          entityId: patientId,
          operationType: 'update',
          baseRevision: Value<int>(existing.revision),
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{
              'id': patientId,
              'revision': nextRevision,
              'changed_fields': diff,
            }),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      return (select(patients)
        ..where((t) => t.id.equals(patientId))).getSingle();
    });
  }

  /// Updates `lastAccessedAt` without incrementing clinical revision or queue noise.
  Future<void> touchLastAccessed(String patientId) async {
    final DateTime now = DateTime.now().toUtc();
    await (update(patients)..where(
      (t) => t.id.equals(patientId),
    )).write(PatientsCompanion(lastAccessedAt: Value<DateTime?>(now)));
  }

  /// Soft-deletes (archives) a patient while retaining history and preventing ID reuse.
  Future<void> softDeletePatient({
    required String patientId,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
    String? reason,
  }) async {
    await transaction<void>(() async {
      final Patient existing =
          await (select(patients)..where(
            (t) => t.id.equals(patientId) & t.deletedAt.isNull(),
          )).getSingle();

      final DateTime now = DateTime.now().toUtc();
      final int nextRevision = existing.revision + 1;

      await (update(patients)..where((t) => t.id.equals(patientId))).write(
        PatientsCompanion(
          deletedAt: Value<DateTime?>(now),
          revision: Value<int>(nextRevision),
          syncState: Value<String>(SyncOperationState.pending.value),
          updatedAt: Value<DateTime>(now),
        ),
      );

      final String cleanReason = _cleanNullable(reason) ?? 'Archived by user';
      await into(auditLogs).insert(
        AuditLogsCompanion.insert(
          id: _idGenerator.newUuid(),
          clinicId: Value<String?>(existing.clinicId),
          actorId: Value<String?>(actorId),
          entityType: 'patients',
          entityId: patientId,
          action: 'archive',
          summary: 'Archived patient ${existing.patientNumber}: $cleanReason',
          createdAt: Value<DateTime>(now),
        ),
      );

      await into(syncOperations).insert(
        SyncOperationsCompanion.insert(
          id: _idGenerator.newUuid(),
          idempotencyKey: 'patients:$patientId:soft_delete:r$nextRevision',
          entityType: 'patients',
          entityId: patientId,
          operationType: 'soft_delete',
          baseRevision: Value<int>(existing.revision),
          payloadJson: Value<String>(
            jsonEncode(<String, Object?>{
              'id': patientId,
              'revision': nextRevision,
              'deleted_at': now.toIso8601String(),
              'reason': cleanReason,
            }),
          ),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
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
