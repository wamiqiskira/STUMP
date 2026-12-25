import 'package:drift/drift.dart';

import 'core_tables.dart';

/// AI Clinical Interview sessions.
class AiSessions extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get patientId => text().references(Patients, #id)();
  TextColumn get caseId => text().references(Cases, #id)();
  TextColumn get clinicianId => text().nullable().references(Profiles, #id)();
  TextColumn get mode => text()();
  TextColumn get language => text().withDefault(const Constant<String>('en'))();
  TextColumn get providerMode =>
      text().withDefault(const Constant<String>('shared_pool'))();
  TextColumn get status =>
      text().withDefault(const Constant<String>('pending'))();
  DateTimeColumn get startedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('local_only'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Ordered transcript segments for AI sessions.
class AiTranscripts extends Table {
  TextColumn get id => text()();
  TextColumn get aiSessionId => text().references(AiSessions, #id)();
  IntColumn get sequenceNo => integer()();
  TextColumn get speaker => text()();
  TextColumn get textContent => text()();
  TextColumn get audioRef => text().nullable()();
  BoolColumn get isPendingUpload =>
      boolean().withDefault(const Constant<bool>(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Structured AI drafts awaiting clinician review.
class AiExtractions extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get aiSessionId => text().references(AiSessions, #id)();
  TextColumn get payloadJson =>
      text().withDefault(const Constant<String>('{}'))();
  TextColumn get unansweredJson =>
      text().withDefault(const Constant<String>('[]'))();
  TextColumn get contradictionsJson =>
      text().withDefault(const Constant<String>('[]'))();
  TextColumn get label =>
      text().withDefault(const Constant<String>('ai_generated'))();
  TextColumn get reviewStatus =>
      text().withDefault(const Constant<String>('pending_review'))();
  TextColumn get reviewedBy => text().nullable().references(Profiles, #id)();
  DateTimeColumn get reviewedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// AI credit wallets (Shared Pool vs BYOK).
class AiWallets extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().nullable().references(Clinics, #id)();
  TextColumn get profileId => text().nullable().references(Profiles, #id)();
  TextColumn get planTier =>
      text().withDefault(const Constant<String>('student'))();
  RealColumn get balanceCredits =>
      real().withDefault(const Constant<double>(0))();
  RealColumn get monthlyQuota =>
      real().withDefault(const Constant<double>(0))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Immutable AI credit transaction ledger.
class AiTransactions extends Table {
  TextColumn get id => text()();
  TextColumn get walletId => text().references(AiWallets, #id)();
  TextColumn get aiSessionId => text().nullable().references(AiSessions, #id)();
  RealColumn get amountCredits => real()();
  TextColumn get transactionType => text()();
  TextColumn get description => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Provider modality usage & cost accounting.
class AiUsage extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().references(Clinics, #id)();
  TextColumn get aiSessionId => text().nullable().references(AiSessions, #id)();
  TextColumn get modelName => text()();
  IntColumn get inputTokens => integer().withDefault(const Constant<int>(0))();
  IntColumn get outputTokens => integer().withDefault(const Constant<int>(0))();
  RealColumn get audioSeconds =>
      real().withDefault(const Constant<double>(0))();
  RealColumn get realtimeSeconds =>
      real().withDefault(const Constant<double>(0))();
  RealColumn get transcriptionSeconds =>
      real().withDefault(const Constant<double>(0))();
  RealColumn get estimatedCostUsd =>
      real().withDefault(const Constant<double>(0))();
  RealColumn get creditsCharged =>
      real().withDefault(const Constant<double>(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Immutable audit log for clinical traceability.
class AuditLogs extends Table {
  TextColumn get id => text()();
  TextColumn get clinicId => text().nullable().references(Clinics, #id)();
  TextColumn get actorId => text().nullable().references(Profiles, #id)();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get action => text()();
  TextColumn get summary => text()();
  TextColumn get diffJson => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Offline-first synchronization outbox queue.
class SyncOperations extends Table {
  TextColumn get id => text()();
  TextColumn get idempotencyKey => text().unique()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get operationType => text()(); // insert | update | soft_delete
  IntColumn get baseRevision => integer().withDefault(const Constant<int>(0))();
  TextColumn get payloadJson =>
      text().withDefault(const Constant<String>('{}'))();
  TextColumn get syncState =>
      text().withDefault(const Constant<String>('pending'))();
  IntColumn get retryCount => integer().withDefault(const Constant<int>(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Key-value synchronization cursor & checkpoint metadata.
class SyncMetadata extends Table {
  TextColumn get key => text()();
  TextColumn get valueText => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{key};
}
