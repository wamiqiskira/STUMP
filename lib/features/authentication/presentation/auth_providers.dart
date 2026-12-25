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
    state = AsyncData<AuthSession?>(session);
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    final EnvironmentConfig env = ref.read(environmentConfigProvider);
    state = AsyncData<AuthSession?>(
      env.hasCloudBackend ? null : defaultOfflineSession(),
    );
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
