import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/constants/clinical_constants.dart';
import '../../core/services/id_generator.dart';
import '../../features/ai_assistant/domain/ai_models.dart';
import '../database.dart';
import '../tables/clinical_tables.dart';
import '../tables/core_tables.dart';
import '../tables/platform_tables.dart';
import 'patients_dao.dart' show PatientWorkspaceDefaults;

part 'ai_dao.g.dart';

/// Offline-first DAO for AI Voice Clinical Interview sessions, transcripts,
/// clinician-gated extractions, and credit wallets (Phase 10).
@DriftAccessor(
  tables: <Type>[
    Cases,
    PatientConsents,
    ClinicalHistories,
    AiSessions,
    AiTranscripts,
    AiExtractions,
    AiWallets,
    AiTransactions,
    AiUsage,
    AuditLogs,
    SyncOperations,
  ],
)
class AiDao extends DatabaseAccessor<AppDatabase> with _$AiDaoMixin {
  AiDao(super.db, {IdGenerator? idGenerator})
    : _idGenerator = idGenerator ?? IdGenerator();

  final IdGenerator _idGenerator;

  Future<PatientConsent?> getActiveAiConsent(String patientId) {
    return (select(patientConsents)..where(
      (t) =>
          t.patientId.equals(patientId) &
          t.consentType.equals(ConsentType.aiProcessing.value) &
          t.granted.equals(true) &
          t.revokedAt.isNull(),
    )).getSingleOrNull();
  }

  /// Ensures a local display wallet row exists (actual authority lives on backend).
  Future<AiWallet> ensureLocalWallet(String clinicId) async {
    final AiWallet? existing =
        await (select(aiWallets)
              ..where((t) => t.clinicId.equals(clinicId))
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) return existing;
    final String id = _idGenerator.newUuid();
    await into(aiWallets).insert(
      AiWalletsCompanion.insert(
        id: id,
        clinicId: Value<String?>(clinicId),
        planTier: const Value<String>('student'),
        balanceCredits: const Value<double>(AiPlanQuotaDefaults.studentMonthly),
        monthlyQuota: const Value<double>(AiPlanQuotaDefaults.studentMonthly),
      ),
    );
    return (select(aiWallets)..where((t) => t.id.equals(id))).getSingle();
  }

  Stream<AiWallet?> watchClinicWallet(String clinicId) {
    return (select(aiWallets)
          ..where((t) => t.clinicId.equals(clinicId))
          ..limit(1))
        .watchSingleOrNull();
  }

  Stream<List<AiSession>> watchCaseSessions(String caseId) {
    return (select(aiSessions)
          ..where((t) => t.caseId.equals(caseId))
          ..orderBy(<OrderingTerm Function($AiSessionsTable)>[
            (t) => OrderingTerm.desc(t.startedAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .watch();
  }

  Future<AiSession> startSessionAtomic({
    required String caseId,
    required String patientId,
    required AiInterviewMode mode,
    required AiLanguage language,
    String providerMode = 'shared_pool',
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<AiSession>(() async {
      final Case c =
          await (select(cases)..where((t) => t.id.equals(caseId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();
      await into(aiSessions).insert(
        AiSessionsCompanion.insert(
          id: id,
          clinicId: c.clinicId,
          patientId: patientId,
          caseId: caseId,
          clinicianId: Value<String?>(actorId),
          mode: mode.value,
          language: Value<String>(language.code),
          providerMode: Value<String>(providerMode),
          status: const Value<String>('active'),
          startedAt: Value<DateTime>(now),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _audit(
        clinicId: c.clinicId,
        actorId: actorId,
        entityType: 'ai_sessions',
        entityId: id,
        action: 'create',
        summary: 'Started AI interview (${mode.label}, ${language.code})',
        payload: <String, Object?>{'caseId': caseId, 'mode': mode.value},
        now: now,
      );
      return (select(aiSessions)..where((t) => t.id.equals(id))).getSingle();
    });
  }

  Future<void> updateSessionStatus({
    required String sessionId,
    required String status,
  }) async {
    final DateTime now = DateTime.now().toUtc();
    await (update(aiSessions)..where((t) => t.id.equals(sessionId))).write(
      AiSessionsCompanion(
        status: Value<String>(status),
        endedAt:
            status == 'completed' || status == 'cancelled'
                ? Value<DateTime?>(now)
                : const Value<DateTime?>.absent(),
        updatedAt: Value<DateTime>(now),
      ),
    );
  }

  Stream<List<AiTranscript>> watchTranscripts(String sessionId) {
    return (select(aiTranscripts)
          ..where((t) => t.aiSessionId.equals(sessionId))
          ..orderBy(<OrderingTerm Function($AiTranscriptsTable)>[
            (t) => OrderingTerm.asc(t.sequenceNo),
            (t) => OrderingTerm.asc(t.rowId),
          ]))
        .watch();
  }

  Future<List<AiTranscript>> getTranscripts(String sessionId) {
    return (select(aiTranscripts)
          ..where((t) => t.aiSessionId.equals(sessionId))
          ..orderBy(<OrderingTerm Function($AiTranscriptsTable)>[
            (t) => OrderingTerm.asc(t.sequenceNo),
            (t) => OrderingTerm.asc(t.rowId),
          ]))
        .get();
  }

  Future<AiTranscript> appendTranscriptAtomic({
    required String sessionId,
    required String speaker, // patient | caregiver | clinician | ai
    required String textContent,
    bool isPendingUpload = false,
  }) async {
    return transaction<AiTranscript>(() async {
      final List<AiTranscript> existing = await getTranscripts(sessionId);
      final int seq = existing.isEmpty ? 1 : existing.last.sequenceNo + 1;
      final String id = _idGenerator.newUuid();
      await into(aiTranscripts).insert(
        AiTranscriptsCompanion.insert(
          id: id,
          aiSessionId: sessionId,
          sequenceNo: seq,
          speaker: speaker,
          textContent: textContent.trim(),
          isPendingUpload: Value<bool>(isPendingUpload),
        ),
      );
      return (select(aiTranscripts)..where((t) => t.id.equals(id))).getSingle();
    });
  }

  Future<void> updateTranscriptText(String transcriptId, String newText) async {
    await (update(aiTranscripts)
      ..where((t) => t.id.equals(transcriptId))).write(
      AiTranscriptsCompanion(textContent: Value<String>(newText.trim())),
    );
  }

  Future<AiExtraction> saveDraftExtractionAtomic({
    required String sessionId,
    required AiExtractionDraft draft,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<AiExtraction>(() async {
      final AiSession session =
          await (select(aiSessions)
            ..where((t) => t.id.equals(sessionId))).getSingle();
      final DateTime now = DateTime.now().toUtc();
      final String id = _idGenerator.newUuid();
      await into(aiExtractions).insert(
        AiExtractionsCompanion.insert(
          id: id,
          clinicId: session.clinicId,
          aiSessionId: sessionId,
          payloadJson: Value<String>(draft.toPayloadJson()),
          unansweredJson: Value<String>(draft.unansweredJson),
          contradictionsJson: Value<String>(draft.contradictionsJson),
          label: const Value<String>('ai_generated'),
          reviewStatus: const Value<String>('pending_review'),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );
      await _audit(
        clinicId: session.clinicId,
        actorId: actorId,
        entityType: 'ai_extractions',
        entityId: id,
        action: 'create',
        summary:
            'Saved ai_generated extraction draft awaiting clinician review',
        payload: <String, Object?>{'sessionId': sessionId},
        now: now,
      );
      return (select(aiExtractions)..where((t) => t.id.equals(id))).getSingle();
    });
  }

  Future<AiExtraction?> getLatestExtraction(String sessionId) {
    return (select(aiExtractions)
          ..where((t) => t.aiSessionId.equals(sessionId))
          ..orderBy(<OrderingTerm Function($AiExtractionsTable)>[
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Mandatory clinician approval gate: ONLY approved drafts promote to `clinical_histories`.
  Future<ClinicalHistory> approveExtractionToHistoryAtomic({
    required String extractionId,
    required AiExtractionDraft reviewedDraft,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    return transaction<ClinicalHistory>(() async {
      final AiExtraction ext =
          await (select(aiExtractions)
            ..where((t) => t.id.equals(extractionId))).getSingle();
      final AiSession session =
          await (select(aiSessions)
            ..where((t) => t.id.equals(ext.aiSessionId))).getSingle();
      final DateTime now = DateTime.now().toUtc();

      await (update(aiExtractions)
        ..where((t) => t.id.equals(extractionId))).write(
        AiExtractionsCompanion(
          payloadJson: Value<String>(reviewedDraft.toPayloadJson()),
          unansweredJson: Value<String>(reviewedDraft.unansweredJson),
          contradictionsJson: Value<String>(reviewedDraft.contradictionsJson),
          reviewStatus: const Value<String>('approved'),
          reviewedBy: Value<String?>(actorId),
          reviewedAt: Value<DateTime?>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      final String historyId = _idGenerator.newUuid();
      await into(clinicalHistories).insert(
        ClinicalHistoriesCompanion.insert(
          id: historyId,
          clinicId: session.clinicId,
          patientId: session.patientId,
          caseId: Value<String?>(session.caseId),
          source: const Value<String>('ai_clinician_approved'),
          structuredJson: Value<String>(reviewedDraft.toPayloadJson()),
          recordedBy: Value<String?>(actorId),
          approvedBy: Value<String?>(actorId),
          approvedAt: Value<DateTime?>(now),
          syncState: Value<String>(SyncOperationState.pending.value),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ),
      );

      await _audit(
        clinicId: session.clinicId,
        actorId: actorId,
        entityType: 'clinical_histories',
        entityId: historyId,
        action: 'approve_ai_draft',
        summary: 'Clinician approved AI-generated history into clinical record',
        payload: <String, Object?>{
          'extractionId': extractionId,
          'sessionId': session.id,
        },
        now: now,
      );
      return (select(clinicalHistories)
        ..where((t) => t.id.equals(historyId))).getSingle();
    });
  }

  Future<void> discardExtractionAtomic({
    required String extractionId,
    String? actorId = PatientWorkspaceDefaults.defaultClinicianId,
  }) async {
    final AiExtraction ext =
        await (select(aiExtractions)
          ..where((t) => t.id.equals(extractionId))).getSingle();
    final DateTime now = DateTime.now().toUtc();
    await (update(aiExtractions)
      ..where((t) => t.id.equals(extractionId))).write(
      AiExtractionsCompanion(
        reviewStatus: const Value<String>('discarded'),
        reviewedBy: Value<String?>(actorId),
        reviewedAt: Value<DateTime?>(now),
        updatedAt: Value<DateTime>(now),
      ),
    );
    await _audit(
      clinicId: ext.clinicId,
      actorId: actorId,
      entityType: 'ai_extractions',
      entityId: extractionId,
      action: 'discard_ai_draft',
      summary: 'Clinician discarded AI-generated draft without promoting',
      payload: <String, Object?>{'sessionId': ext.aiSessionId},
      now: now,
    );
  }

  Future<void> _audit({
    required String clinicId,
    required String? actorId,
    required String entityType,
    required String entityId,
    required String action,
    required String summary,
    required Map<String, Object?> payload,
    required DateTime now,
  }) async {
    await into(auditLogs).insert(
      AuditLogsCompanion.insert(
        id: _idGenerator.newUuid(),
        clinicId: Value<String?>(clinicId),
        actorId: Value<String?>(actorId),
        entityType: entityType,
        entityId: entityId,
        action: action,
        summary: summary,
        diffJson: Value<String?>(jsonEncode(payload)),
        createdAt: Value<DateTime>(now),
      ),
    );
    await into(syncOperations).insert(
      SyncOperationsCompanion.insert(
        id: _idGenerator.newUuid(),
        idempotencyKey:
            '$entityType:$entityId:$action:${_idGenerator.newUuid()}',
        entityType: entityType,
        entityId: entityId,
        operationType: action == 'approve_ai_draft' ? 'insert' : action,
        payloadJson: Value<String>(jsonEncode(payload)),
        syncState: Value<String>(SyncOperationState.pending.value),
        createdAt: Value<DateTime>(now),
        updatedAt: Value<DateTime>(now),
      ),
    );
  }
}
