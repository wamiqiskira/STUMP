import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/daos/cases_dao.dart';
import '../../../database/database.dart';
import '../../../database/database_provider.dart';
import '../data/case_repository.dart';

final Provider<CaseRepository> caseRepositoryProvider =
    Provider<CaseRepository>((Ref ref) {
      return DriftCaseRepository(ref.watch(appDatabaseProvider).casesDao);
    });

class CaseSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value;
  void clear() => state = '';
}

final NotifierProvider<CaseSearchQueryNotifier, String>
caseSearchQueryProvider = NotifierProvider<CaseSearchQueryNotifier, String>(
  CaseSearchQueryNotifier.new,
);

class CaseDomainFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setDomain(String? domain) => state = domain;
}

final NotifierProvider<CaseDomainFilterNotifier, String?>
caseDomainFilterProvider = NotifierProvider<CaseDomainFilterNotifier, String?>(
  CaseDomainFilterNotifier.new,
);

class CaseStatusFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setStatus(String? status) => state = status;
}

final NotifierProvider<CaseStatusFilterNotifier, String?>
caseStatusFilterProvider = NotifierProvider<CaseStatusFilterNotifier, String?>(
  CaseStatusFilterNotifier.new,
);

class CaseSortNotifier extends Notifier<CaseSort> {
  @override
  CaseSort build() => CaseSort.recentlyUpdated;

  void setSort(CaseSort sort) => state = sort;
}

final NotifierProvider<CaseSortNotifier, CaseSort> caseSortProvider =
    NotifierProvider<CaseSortNotifier, CaseSort>(CaseSortNotifier.new);

final StreamProvider<List<CaseListItem>> caseListProvider =
    StreamProvider<List<CaseListItem>>((Ref ref) {
      return ref
          .watch(caseRepositoryProvider)
          .watchCases(
            query: ref.watch(caseSearchQueryProvider),
            domainFilter: ref.watch(caseDomainFilterProvider),
            statusFilter: ref.watch(caseStatusFilterProvider),
            sort: ref.watch(caseSortProvider),
          );
    });

final StreamProviderFamily<CaseListItem?, String> caseByIdProvider =
    StreamProvider.family<CaseListItem?, String>((Ref ref, String caseId) {
      return ref.watch(caseRepositoryProvider).watchCaseById(caseId);
    });

final StreamProviderFamily<List<AuditLog>, String> caseHistoryProvider =
    StreamProvider.family<List<AuditLog>, String>((Ref ref, String caseId) {
      return ref.watch(caseRepositoryProvider).watchCaseHistory(caseId);
    });

final StreamProviderFamily<List<DeviceCategory>, bool>
deviceCategoriesProvider = StreamProvider.family<List<DeviceCategory>, bool>((
  Ref ref,
  bool includeInactive,
) {
  return ref
      .watch(caseRepositoryProvider)
      .watchCategories(includeInactive: includeInactive);
});

final StreamProviderFamily<List<Device>, bool> allDevicesProvider =
    StreamProvider.family<List<Device>, bool>((Ref ref, bool includeInactive) {
      return ref
          .watch(caseRepositoryProvider)
          .watchDevices(includeInactive: includeInactive);
    });
