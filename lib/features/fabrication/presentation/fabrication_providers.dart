import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/database.dart';
import '../../../database/database_provider.dart';

final StreamProviderFamily<List<CastingRecord>, String> caseCastingsProvider =
    StreamProvider.family<List<CastingRecord>, String>(
      (Ref ref, String caseId) =>
          ref.watch(appDatabaseProvider).fabricationDao.watchCastings(caseId),
    );

final StreamProviderFamily<List<ScanRecord>, String> caseScansProvider =
    StreamProvider.family<List<ScanRecord>, String>(
      (Ref ref, String caseId) =>
          ref.watch(appDatabaseProvider).fabricationDao.watchScans(caseId),
    );

final StreamProviderFamily<List<DesignRecord>, String> caseDesignsProvider =
    StreamProvider.family<List<DesignRecord>, String>(
      (Ref ref, String caseId) =>
          ref.watch(appDatabaseProvider).fabricationDao.watchDesigns(caseId),
    );

final StreamProviderFamily<List<FabricationRecord>, String>
caseFabricationsProvider =
    StreamProvider.family<List<FabricationRecord>, String>(
      (Ref ref, String caseId) => ref
          .watch(appDatabaseProvider)
          .fabricationDao
          .watchFabrications(caseId),
    );

final StreamProviderFamily<List<FittingRecord>, String> caseFittingsProvider =
    StreamProvider.family<List<FittingRecord>, String>(
      (Ref ref, String caseId) =>
          ref.watch(appDatabaseProvider).fabricationDao.watchFittings(caseId),
    );

final StreamProviderFamily<List<DeliveryRecord>, String>
caseDeliveriesProvider = StreamProvider.family<List<DeliveryRecord>, String>(
  (Ref ref, String caseId) =>
      ref.watch(appDatabaseProvider).fabricationDao.watchDeliveries(caseId),
);

final StreamProviderFamily<List<FollowUp>, String> caseFollowUpsProvider =
    StreamProvider.family<List<FollowUp>, String>(
      (Ref ref, String caseId) =>
          ref.watch(appDatabaseProvider).fabricationDao.watchFollowUps(caseId),
    );
