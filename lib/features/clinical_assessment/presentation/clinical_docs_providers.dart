import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/database.dart';
import '../../../database/database_provider.dart';
import '../data/clinical_docs_repository.dart';

final Provider<ClinicalDocsRepository> clinicalDocsRepositoryProvider =
    Provider<ClinicalDocsRepository>((Ref ref) {
      return DriftClinicalDocsRepository(
        ref.watch(appDatabaseProvider).clinicalDocsDao,
      );
    });

final StreamProviderFamily<List<Visit>, String> caseVisitsProvider =
    StreamProvider.family<List<Visit>, String>((Ref ref, String caseId) {
      return ref.watch(clinicalDocsRepositoryProvider).watchCaseVisits(caseId);
    });

final StreamProviderFamily<List<ClinicalHistory>, String>
caseHistoriesProvider = StreamProvider.family<List<ClinicalHistory>, String>((
  Ref ref,
  String caseId,
) {
  return ref.watch(clinicalDocsRepositoryProvider).watchCaseHistories(caseId);
});

final StreamProviderFamily<List<ClinicalAssessment>, String>
caseAssessmentsProvider = StreamProvider.family<
  List<ClinicalAssessment>,
  String
>((Ref ref, String caseId) {
  return ref.watch(clinicalDocsRepositoryProvider).watchCaseAssessments(caseId);
});

final StreamProviderFamily<List<ClinicalNote>, String> caseNotesProvider =
    StreamProvider.family<List<ClinicalNote>, String>((Ref ref, String caseId) {
      return ref.watch(clinicalDocsRepositoryProvider).watchCaseNotes(caseId);
    });

final StreamProviderFamily<List<AuditLog>, String> noteRevisionsProvider =
    StreamProvider.family<List<AuditLog>, String>((Ref ref, String noteId) {
      return ref
          .watch(clinicalDocsRepositoryProvider)
          .watchNoteRevisions(noteId);
    });
