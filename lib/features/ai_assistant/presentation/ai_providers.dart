import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/environment.dart';
import '../../../core/services/app_providers.dart';
import '../../../database/database.dart';
import '../../../database/database_provider.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../data/ai_gateway_service.dart';
import '../data/siwc_ai_gateway_service.dart';
import '../data/siwc_auth_service.dart';

/// Public-client OAuth 2.0 + PKCE Sign in with ChatGPT (SIWC) service.
final Provider<SiwcAuthService> siwcAuthServiceProvider =
    Provider<SiwcAuthService>((Ref ref) {
      return SiwcAuthService(storage: ref.watch(secureStorageServiceProvider));
    });

/// Reactive ChatGPT token-sharing session stored securely in OS Keystore/Keychain.
class SiwcSessionNotifier extends AsyncNotifier<SiwcSession?> {
  @override
  Future<SiwcSession?> build() {
    return ref.watch(siwcAuthServiceProvider).restoreSession();
  }

  Future<void> completeAuthorization({
    required SiwcPendingAuth pending,
    required String code,
    required String returnedState,
    String? returnedClientId,
    Future<void> Function()? waitForForegroundOnPreConnectError,
    DateTime? callbackReceivedAt,
    List<String> callbackQueryKeys = const <String>[],
    String? callbackScope,
  }) async {
    final SiwcSession session = await ref
        .read(siwcAuthServiceProvider)
        .completeAuthorization(
          pending: pending,
          code: code,
          returnedState: returnedState,
          returnedClientId: returnedClientId,
          waitForForegroundOnPreConnectError:
              waitForForegroundOnPreConnectError,
          callbackReceivedAt: callbackReceivedAt,
          callbackQueryKeys: callbackQueryKeys,
          callbackScope: callbackScope,
        );
    state = AsyncData<SiwcSession?>(session);
  }

  Future<void> disconnect() async {
    await ref.read(siwcAuthServiceProvider).disconnect();
    state = const AsyncData<SiwcSession?>(null);
  }

  /// Disconnects and clears the saved issued `client_id` so the next sign-in
  /// re-registers dynamically with another ChatGPT account or workspace.
  Future<void> resetDynamicRegistration() async {
    final SiwcAuthService service = ref.read(siwcAuthServiceProvider);
    await service.disconnect();
    await service.clearSavedClientId();
    state = const AsyncData<SiwcSession?>(null);
  }
}

final AsyncNotifierProvider<SiwcSessionNotifier, SiwcSession?>
siwcSessionProvider = AsyncNotifierProvider<SiwcSessionNotifier, SiwcSession?>(
  SiwcSessionNotifier.new,
);

/// Primary AI provider: Bring Your Own ChatGPT (SIWC) via `/v1/responses`.
///
/// Zero platform-hosted/native OpenAI API keys are used or embedded. When the
/// clinician has not connected a ChatGPT account, [SiwcChatGptAiGatewayService]
/// delegates safely to [OfflinePendingAiService] without fabricating data.
final Provider<AiGatewayService> aiGatewayServiceProvider =
    Provider<AiGatewayService>((Ref ref) {
      final EnvironmentConfig env = ref.watch(environmentConfigProvider);
      return SiwcChatGptAiGatewayService(
        authService: ref.watch(siwcAuthServiceProvider),
        model: env.siwcModel,
      );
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
