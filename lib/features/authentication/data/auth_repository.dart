import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../app/environment.dart';
import '../../../core/constants/clinical_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/secure_storage_service.dart';
import '../domain/auth_models.dart';

/// Backend-agnostic authentication repository keeping Supabase SDK out of UI.
abstract class AuthRepository {
  Future<AuthSession?> restoreSession();
  Future<AuthSession> signIn({required String email, required String password});
  Future<AuthSession> signUp({
    required String email,
    required String password,
    required String fullName,
  });
  Future<AuthSession?> refreshSession(AuthSession current);
  Future<void> signOut();
  Future<AuthSession> switchLocalRole(UserRole role);
}

const String _sessionStorageKey = 'po_clinical_auth_session_v1';

/// Offline-only auth repository active when no cloud backend is configured.
class LocalOfflineAuthRepository implements AuthRepository {
  LocalOfflineAuthRepository(this._storage);

  final SecureStorageService _storage;

  @override
  Future<AuthSession?> restoreSession() async {
    final String? raw = await _storage.read(key: _sessionStorageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map<String, Object?>) {
          return AuthSession.fromStorageJson(decoded);
        }
      } catch (_) {
        // fallback below
      }
    }
    return defaultOfflineSession();
  }

  @override
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async {
    throw const OfflineException(
      'Cloud backend is not configured. Supply SUPABASE_URL and '
      'SUPABASE_ANON_KEY via --dart-define to sign in.',
    );
  }

  @override
  Future<AuthSession> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {
    throw const OfflineException(
      'Cloud backend is not configured. Supply SUPABASE_URL and '
      'SUPABASE_ANON_KEY via --dart-define to create a cloud account.',
    );
  }

  @override
  Future<AuthSession?> refreshSession(AuthSession current) async => current;

  @override
  Future<void> signOut() async {
    await _storage.delete(key: _sessionStorageKey);
  }

  @override
  Future<AuthSession> switchLocalRole(UserRole role) async {
    final AuthSession updated = defaultOfflineSession(role: role);
    await _storage.write(
      key: _sessionStorageKey,
      value: jsonEncode(updated.toStorageJson()),
    );
    return updated;
  }
}

/// REST adapter for Supabase GoTrue authentication with encrypted token storage.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({
    required EnvironmentConfig environment,
    required SecureStorageService storage,
    Dio? dio,
  }) : _env = environment,
       _storage = storage,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: environment.supabaseUrl,
               connectTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 15),
               headers: <String, String>{
                 'apikey': environment.supabaseAnonKey,
                 'Content-Type': 'application/json',
               },
             ),
           );

  final EnvironmentConfig _env;
  final SecureStorageService _storage;
  final Dio _dio;

  @override
  Future<AuthSession?> restoreSession() async {
    final String? raw = await _storage.read(key: _sessionStorageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return null;
      final AuthSession session = AuthSession.fromStorageJson(decoded);
      if (session.isExpired && session.refreshToken != null) {
        return await refreshSession(session);
      }
      return session;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final Response<Map<String, Object?>> res = await _dio
          .post<Map<String, Object?>>(
            '/auth/v1/token',
            queryParameters: <String, String>{'grant_type': 'password'},
            data: <String, String>{'email': email.trim(), 'password': password},
          );
      final AuthSession session = _parseAuthResponse(res.data ?? const {});
      await _persist(session);
      return session;
    } on DioException catch (e) {
      throw AuthException('Sign-in failed: ${_extractError(e)}');
    }
  }

  @override
  Future<AuthSession> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {
    try {
      final Response<Map<String, Object?>> res = await _dio
          .post<Map<String, Object?>>(
            '/auth/v1/signup',
            data: <String, Object?>{
              'email': email.trim(),
              'password': password,
              'data': <String, String>{'full_name': fullName.trim()},
            },
          );
      final Map<String, Object?> data = res.data ?? const {};
      if (data['access_token'] == null) {
        throw const AuthException(
          'Account created. Check your email to confirm before signing in.',
        );
      }
      final AuthSession session = _parseAuthResponse(data);
      await _persist(session);
      return session;
    } on DioException catch (e) {
      throw AuthException('Sign-up failed: ${_extractError(e)}');
    }
  }

  @override
  Future<AuthSession?> refreshSession(AuthSession current) async {
    if (current.refreshToken == null || current.refreshToken!.isEmpty) {
      return null;
    }
    try {
      final Response<Map<String, Object?>> res = await _dio
          .post<Map<String, Object?>>(
            '/auth/v1/token',
            queryParameters: <String, String>{'grant_type': 'refresh_token'},
            data: <String, String>{'refresh_token': current.refreshToken!},
          );
      final AuthSession refreshed = _parseAuthResponse(
        res.data ?? const {},
        fallbackClinicId: current.clinicId,
        fallbackClinicName: current.clinicName,
        fallbackRole: current.role,
      );
      await _persist(refreshed);
      return refreshed;
    } on DioException {
      await signOut();
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      final AuthSession? existing = await restoreSession();
      if (existing?.accessToken != null && _env.hasCloudBackend) {
        await _dio.post<void>(
          '/auth/v1/logout',
          options: Options(
            headers: <String, String>{
              'Authorization': 'Bearer ${existing!.accessToken}',
            },
          ),
        );
      }
    } catch (_) {
      // Always revoke local credentials even if offline.
    } finally {
      await _storage.delete(key: _sessionStorageKey);
    }
  }

  @override
  Future<AuthSession> switchLocalRole(UserRole role) async {
    throw const AuthException(
      'Role switching is disabled in cloud mode. Roles are enforced by the server.',
    );
  }

  AuthSession _parseAuthResponse(
    Map<String, Object?> data, {
    String fallbackClinicId = '',
    String fallbackClinicName = 'Cloud Clinic',
    UserRole fallbackRole = UserRole.prosthetist,
  }) {
    final Map<String, Object?> user =
        (data['user'] as Map<String, Object?>?) ?? const {};
    final Map<String, Object?> meta =
        (user['user_metadata'] as Map<String, Object?>?) ?? const {};
    final Map<String, Object?> appMeta =
        (user['app_metadata'] as Map<String, Object?>?) ?? const {};
    final int expiresIn = (data['expires_in'] as num?)?.toInt() ?? 3600;
    final String rawRole = (appMeta['role'] as String?) ?? fallbackRole.value;
    final UserRole role = UserRole.values.firstWhere(
      (UserRole r) => r.value == rawRole,
      orElse: () => fallbackRole,
    );

    return AuthSession(
      userId: (user['id'] as String?) ?? '',
      email: (user['email'] as String?) ?? '',
      fullName:
          (meta['full_name'] as String?) ??
          (user['email'] as String?) ??
          'Clinician',
      clinicId: (appMeta['clinic_id'] as String?) ?? fallbackClinicId,
      clinicName: (appMeta['clinic_name'] as String?) ?? fallbackClinicName,
      role: role,
      isOfflineLocalMode: false,
      accessToken: data['access_token'] as String?,
      refreshToken: data['refresh_token'] as String?,
      expiresAt: DateTime.now().toUtc().add(Duration(seconds: expiresIn)),
    );
  }

  Future<void> _persist(AuthSession session) {
    return _storage.write(
      key: _sessionStorageKey,
      value: jsonEncode(session.toStorageJson()),
    );
  }

  String _extractError(DioException e) {
    final Object? body = e.response?.data;
    if (body is Map<String, Object?>) {
      final Object? msg =
          body['error_description'] ?? body['msg'] ?? body['message'];
      if (msg != null) return msg.toString();
    }
    return e.message ?? 'Network error';
  }
}
