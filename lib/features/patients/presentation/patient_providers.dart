import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/daos/patients_dao.dart';
import '../../../database/database.dart';
import '../../../database/database_provider.dart';
import '../data/patient_repository.dart';

/// Repository provider backed by local Drift SQLite.
final Provider<PatientRepository> patientRepositoryProvider =
    Provider<PatientRepository>((Ref ref) {
      return DriftPatientRepository(ref.watch(appDatabaseProvider).patientsDao);
    });

/// Search query state for the patient directory.
class PatientSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value;
  void clear() => state = '';
}

final NotifierProvider<PatientSearchQueryNotifier, String>
patientSearchQueryProvider =
    NotifierProvider<PatientSearchQueryNotifier, String>(
      PatientSearchQueryNotifier.new,
    );

/// Active filter chip state for the patient directory.
class PatientFilterNotifier extends Notifier<PatientFilter> {
  @override
  PatientFilter build() => PatientFilter.all;

  void setFilter(PatientFilter filter) => state = filter;
}

final NotifierProvider<PatientFilterNotifier, PatientFilter>
patientFilterProvider = NotifierProvider<PatientFilterNotifier, PatientFilter>(
  PatientFilterNotifier.new,
);

/// Active sort order state for the patient directory.
class PatientSortNotifier extends Notifier<PatientSort> {
  @override
  PatientSort build() => PatientSort.recentlyAccessed;

  void setSort(PatientSort sort) => state = sort;
}

final NotifierProvider<PatientSortNotifier, PatientSort> patientSortProvider =
    NotifierProvider<PatientSortNotifier, PatientSort>(PatientSortNotifier.new);

/// Live filtered & sorted patient list stream.
final StreamProvider<List<PatientListItem>> patientListProvider =
    StreamProvider<List<PatientListItem>>((Ref ref) {
      final PatientRepository repo = ref.watch(patientRepositoryProvider);
      final String query = ref.watch(patientSearchQueryProvider);
      final PatientFilter filter = ref.watch(patientFilterProvider);
      final PatientSort sort = ref.watch(patientSortProvider);
      return repo.watchPatients(query: query, filter: filter, sort: sort);
    });

final StreamProviderFamily<Patient?, String> patientByIdProvider =
    StreamProvider.family<Patient?, String>((Ref ref, String patientId) {
      return ref.watch(patientRepositoryProvider).watchPatientById(patientId);
    });

final StreamProviderFamily<List<PatientConsent>, String>
patientConsentsProvider = StreamProvider.family<List<PatientConsent>, String>((
  Ref ref,
  String patientId,
) {
  return ref.watch(patientRepositoryProvider).watchPatientConsents(patientId);
});

final StreamProviderFamily<List<Case>, String> patientCasesProvider =
    StreamProvider.family<List<Case>, String>((Ref ref, String patientId) {
      return ref.watch(patientRepositoryProvider).watchPatientCases(patientId);
    });

final StreamProviderFamily<List<Measurement>, String>
patientMeasurementsProvider = StreamProvider.family<List<Measurement>, String>((
  Ref ref,
  String patientId,
) {
  return ref
      .watch(patientRepositoryProvider)
      .watchPatientMeasurements(patientId);
});

final StreamProviderFamily<List<ClinicalHistory>, String>
patientHistoriesProvider = StreamProvider.family<List<ClinicalHistory>, String>(
  (Ref ref, String patientId) {
    return ref
        .watch(patientRepositoryProvider)
        .watchPatientHistories(patientId);
  },
);

final StreamProviderFamily<List<Photograph>, String>
patientPhotographsProvider = StreamProvider.family<List<Photograph>, String>((
  Ref ref,
  String patientId,
) {
  return ref
      .watch(patientRepositoryProvider)
      .watchPatientPhotographs(patientId);
});

final StreamProviderFamily<List<Document>, String> patientDocumentsProvider =
    StreamProvider.family<List<Document>, String>((Ref ref, String patientId) {
      return ref
          .watch(patientRepositoryProvider)
          .watchPatientDocuments(patientId);
    });

final StreamProviderFamily<List<FollowUp>, String> patientFollowUpsProvider =
    StreamProvider.family<List<FollowUp>, String>((Ref ref, String patientId) {
      return ref
          .watch(patientRepositoryProvider)
          .watchPatientFollowUps(patientId);
    });

final StreamProviderFamily<List<AuditLog>, String> patientAuditLogsProvider =
    StreamProvider.family<List<AuditLog>, String>((Ref ref, String patientId) {
      return ref
          .watch(patientRepositoryProvider)
          .watchPatientAuditLogs(patientId);
    });

final FutureProvider<List<Profile>> activeCliniciansProvider =
    FutureProvider<List<Profile>>((Ref ref) {
      return ref.watch(patientRepositoryProvider).listActiveClinicians();
    });
