import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/daos/dashboard_dao.dart';
import '../../../database/database.dart';
import '../../../database/database_provider.dart';

/// Streams live pipeline counts from local SQLite.
final StreamProvider<DashboardMetrics> dashboardMetricsProvider =
    StreamProvider<DashboardMetrics>((Ref ref) {
      return ref
          .watch(appDatabaseProvider)
          .dashboardDao
          .watchDashboardMetrics();
    });

/// Streams recently accessed active patients from local SQLite.
final StreamProvider<List<Patient>> recentPatientsProvider =
    StreamProvider<List<Patient>>((Ref ref) {
      return ref.watch(appDatabaseProvider).dashboardDao.watchRecentPatients();
    });

/// Streams recent audit log activities from local SQLite.
final StreamProvider<List<AuditLog>> recentActivitiesProvider =
    StreamProvider<List<AuditLog>>((Ref ref) {
      return ref
          .watch(appDatabaseProvider)
          .dashboardDao
          .watchRecentActivities();
    });

/// Current Dashboard search query state.
class DashboardSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) {
    state = value;
  }

  void clear() {
    state = '';
  }
}

final NotifierProvider<DashboardSearchQueryNotifier, String>
dashboardSearchQueryProvider =
    NotifierProvider<DashboardSearchQueryNotifier, String>(
      DashboardSearchQueryNotifier.new,
    );

/// Executes live SQLite search across patients and cases.
final FutureProvider<List<OverviewSearchResult>>
dashboardSearchResultsProvider = FutureProvider<List<OverviewSearchResult>>((
  Ref ref,
) async {
  final String query = ref.watch(dashboardSearchQueryProvider).trim();
  if (query.isEmpty) return const <OverviewSearchResult>[];
  return ref.watch(appDatabaseProvider).dashboardDao.searchOverview(query);
});
