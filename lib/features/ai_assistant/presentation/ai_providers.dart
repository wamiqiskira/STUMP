import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/environment.dart';
import '../../../core/services/app_providers.dart';
import '../../../database/database.dart';
import '../../../database/database_provider.dart';
import '../data/ai_gateway_service.dart';

final Provider<AiGatewayService> aiGatewayServiceProvider =
    Provider<AiGatewayService>((Ref ref) {
      final EnvironmentConfig env = ref.watch(environmentConfigProvider);
      if (env.hasCloudBackend) {
        return SupabaseAiGatewayService(environment: env);
      }
      return const OfflinePendingAiService();
    });

final StreamProviderFamily<List<AiSession>, String> caseAiSessionsProvider =
    StreamProvider.family<List<AiSession>, String>((Ref ref, String caseId) {
      return ref.watch(appDatabaseProvider).aiDao.watchCaseSessions(caseId);
    });

final StreamProviderFamily<List<AiTranscript>, String> aiTranscriptsProvider =
    StreamProvider.family<List<AiTranscript>, String>((
      Ref ref,
      String sessionId,
    ) {
      return ref.watch(appDatabaseProvider).aiDao.watchTranscripts(sessionId);
    });

final StreamProviderFamily<AiWallet?, String> clinicAiWalletProvider =
    StreamProvider.family<AiWallet?, String>((Ref ref, String clinicId) {
      return ref.watch(appDatabaseProvider).aiDao.watchClinicWallet(clinicId);
    });
