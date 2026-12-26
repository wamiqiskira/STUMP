import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/environment.dart';
import '../../../core/constants/clinical_constants.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/secure_storage_service.dart';
import '../data/auth_repository.dart';
import '../domain/auth_models.dart';

final Provider<SecureStorageService> secureStorageServiceProvider =
    Provider<SecureStorageService>((Ref ref) => SecureStorageService());

final Provider<AuthRepository> authRepositoryProvider =
    Provider<AuthRepository>((Ref ref) {
      final EnvironmentConfig env = ref.watch(environmentConfigProvider);
      final SecureStorageService storage = ref.watch(
        secureStorageServiceProvider,
      );
      if (env.hasCloudBackend) {
        return SupabaseAuthRepository(environment: env, storage: storage);
      }
      return LocalOfflineAuthRepository(storage);
    });

const String _offlineGuestKey = 'po_clinical_offline_guest_v1';

/// Tracks whether the clinician chose to continue offline without signing in
/// on the first-open welcome gate.
class OfflineGuestModeNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final String? raw = await ref
        .watch(secureStorageServiceProvider)
        .read(key: _offlineGuestKey);
    return raw == 'true';
  }

  Future<void> enableOfflineGuest() async {
    await ref
        .read(secureStorageServiceProvider)
        .write(key: _offlineGuestKey, value: 'true');
    state = const AsyncData<bool>(true);
  }

  Future<void> clearOfflineGuest() async {
    await ref.read(secureStorageServiceProvider).delete(key: _offlineGuestKey);
    state = const AsyncData<bool>(false);
  }
}

final AsyncNotifierProvider<OfflineGuestModeNotifier, bool>
offlineGuestModeProvider =
    AsyncNotifierProvider<OfflineGuestModeNotifier, bool>(
      OfflineGuestModeNotifier.new,
    );

/// Active authentication session notifier (offline local mode or cloud JWT).
class AuthSessionNotifier extends AsyncNotifier<AuthSession?> {
  @override
  Future<AuthSession?> build() {
    return ref.watch(authRepositoryProvider).restoreSession();
  }

  Future<void> signIn({required String email, required String password}) async {
    final AuthSession session = await ref
        .read(authRepositoryProvider)
        .signIn(email: email, password: password);
    await ref.read(offlineGuestModeProvider.notifier).clearOfflineGuest();
    state = AsyncData<AuthSession?>(session);
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {
    final AuthSession session = await ref
        .read(authRepositoryProvider)
        .signUp(email: email, password: password, fullName: fullName);
    await ref.read(offlineGuestModeProvider.notifier).clearOfflineGuest();
    state = AsyncData<AuthSession?>(session);
  }

  Future<void> completeGoogleOAuth({
    required SupabaseOAuthPending pending,
    required String authCode,
  }) async {
    final AuthSession session = await ref
        .read(authRepositoryProvider)
        .completeGoogleOAuth(pending: pending, authCode: authCode);
    await ref.read(offlineGuestModeProvider.notifier).clearOfflineGuest();
    state = AsyncData<AuthSession?>(session);
  }

  Future<void> signInWithGoogleIdToken({
    required String idToken,
    String? accessToken,
    String? nonce,
  }) async {
    final AuthSession session = await ref
        .read(authRepositoryProvider)
        .signInWithGoogleIdToken(
          idToken: idToken,
          accessToken: accessToken,
          nonce: nonce,
        );
    await ref.read(offlineGuestModeProvider.notifier).clearOfflineGuest();
    state = AsyncData<AuthSession?>(session);
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    final EnvironmentConfig env = ref.read(environmentConfigProvider);
    if (env.hasCloudBackend) {
      await ref.read(offlineGuestModeProvider.notifier).clearOfflineGuest();
      state = const AsyncData<AuthSession?>(null);
    } else {
      state = AsyncData<AuthSession?>(defaultOfflineSession());
    }
  }

  Future<void> switchLocalRole(UserRole role) async {
    final AuthSession updated = await ref
        .read(authRepositoryProvider)
        .switchLocalRole(role);
    state = AsyncData<AuthSession?>(updated);
  }
}

final AsyncNotifierProvider<AuthSessionNotifier, AuthSession?>
authSessionProvider = AsyncNotifierProvider<AuthSessionNotifier, AuthSession?>(
  AuthSessionNotifier.new,
);
