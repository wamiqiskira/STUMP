import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import '../../../app/environment.dart';
import '../../../core/constants/clinical_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/resilient_http_client.dart';
import '../../../core/services/secure_storage_service.dart';
import '../domain/auth_models.dart';

/// Ephemeral PKCE state held in memory for a Supabase OAuth browser sign-in.
class SupabaseOAuthPending {
  const SupabaseOAuthPending({
    required this.authorizeUri,
    required this.redirectUri,
    required this.codeVerifier,
    required this.codeChallenge,
  });

  final Uri authorizeUri;
  final String redirectUri;
  final String codeVerifier;
  final String codeChallenge;
}

/// Backend-agnostic authentication repository keeping Supabase SDK out of UI.
abstract class AuthRepository {
  Future<AuthSession?> restoreSession();
  Future<AuthSession> signIn({required String email, required String password});
  Future<AuthSession> signUp({
    required String email,
    required String password,
    required String fullName,
  });
  SupabaseOAuthPending beginGoogleOAuth({required String redirectUri});
  Future<AuthSession> completeGoogleOAuth({
    required SupabaseOAuthPending pending,
    required String authCode,
  });
  Future<AuthSession> signInWithGoogleIdToken({
    required String idToken,
    String? accessToken,
    String? nonce,
  });
  Future<AuthSession?> refreshSession(AuthSession current);
  Future<void> signOut();
  Future<AuthSession> switchLocalRole(UserRole role);

  /// Generates a high-entropy RFC 7636 PKCE verifier.
  static String generatePkceVerifier({int byteLength = 64}) {
    final Random rng = Random.secure();
    final List<int> bytes = List<int>.generate(
      byteLength,
      (_) => rng.nextInt(256),
    );
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  /// Derives `S256` PKCE code challenge from a verifier.
  static String derivePkceChallenge(String codeVerifier) {
    final Digest digest = sha256.convert(ascii.encode(codeVerifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  /// Parses an OAuth callback URL (`?code=...` or `?error=...`) or raw code.
  static ({String code, String? error, String? errorDescription})
  parseOAuthCallbackInput(String input) {
    final String trimmed = input.trim();
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri != null &&
        (uri.queryParameters.containsKey('code') ||
            uri.queryParameters.containsKey('error'))) {
      return (
        code: uri.queryParameters['code'] ?? '',
        error: uri.queryParameters['error'],
        errorDescription: uri.queryParameters['error_description'],
      );
    }
    return (code: trimmed, error: null, errorDescription: null);
  }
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
  SupabaseOAuthPending beginGoogleOAuth({required String redirectUri}) {
    throw const OfflineException(
      'Cloud backend is not configured. Rebuild with SUPABASE_URL and '
      'SUPABASE_ANON_KEY to enable Sign in with Google.',
    );
  }

  @override
  Future<AuthSession> completeGoogleOAuth({
    required SupabaseOAuthPending pending,
    required String authCode,
  }) async {
    throw const OfflineException(
      'Cloud backend is not configured. Rebuild with SUPABASE_URL and '
      'SUPABASE_ANON_KEY to enable Sign in with Google.',
    );
  }

  @override
  Future<AuthSession> signInWithGoogleIdToken({
    required String idToken,
    String? accessToken,
    String? nonce,
  }) async {
    throw const OfflineException(
      'Cloud backend is not configured. Rebuild with SUPABASE_URL and '
      'SUPABASE_ANON_KEY to enable native Sign in with Google.',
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
           ResilientHttpClient.createDio(
             baseUrl: environment.supabaseUrl,
             connectTimeout: const Duration(seconds: 20),
             receiveTimeout: const Duration(seconds: 20),
             headers: <String, Object?>{
               'apikey': environment.supabaseAnonKey,
               'Content-Type': 'application/json',
             },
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
      final Response<Map<String, Object?>> res =
          await ResilientHttpClient.runWithConnectionRetry(
            () => _dio.post<Map<String, Object?>>(
              '/auth/v1/token',
              queryParameters: <String, String>{'grant_type': 'password'},
              data: <String, String>{
                'email': email.trim(),
                'password': password,
              },
            ),
          );
      final AuthSession parsed = _parseAuthResponse(res.data ?? const {});
      final AuthSession session = await _enrichClinicMembership(parsed);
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
      final Response<Map<String, Object?>> res =
          await ResilientHttpClient.runWithConnectionRetry(
            () => _dio.post<Map<String, Object?>>(
              '/auth/v1/signup',
              data: <String, Object?>{
                'email': email.trim(),
                'password': password,
                'data': <String, String>{'full_name': fullName.trim()},
              },
            ),
          );
      final Map<String, Object?> data = res.data ?? const {};
      if (data['access_token'] == null) {
        throw const AuthException(
          'Account created. Check your email to confirm before signing in.',
        );
      }
      final AuthSession parsed = _parseAuthResponse(data);
      final AuthSession session = await _enrichClinicMembership(parsed);
      await _persist(session);
      return session;
    } on DioException catch (e) {
      throw AuthException('Sign-up failed: ${_extractError(e)}');
    }
  }

  @override
  SupabaseOAuthPending beginGoogleOAuth({required String redirectUri}) {
    final String trimmedRedirect = redirectUri.trim();
    if (trimmedRedirect.isEmpty) {
      throw const AuthException(
        'Missing redirect URI for Google OAuth sign-in.',
      );
    }
    final String verifier = AuthRepository.generatePkceVerifier();
    final String challenge = AuthRepository.derivePkceChallenge(verifier);
    final Uri authorizeUri = Uri.parse(
      '${_env.supabaseUrl}/auth/v1/authorize',
    ).replace(
      queryParameters: <String, String>{
        'provider': 'google',
        'redirect_to': trimmedRedirect,
        'code_challenge': challenge,
        'code_challenge_method': 's256',
        'access_type': 'offline',
        'prompt': 'select_account',
      },
    );
    return SupabaseOAuthPending(
      authorizeUri: authorizeUri,
      redirectUri: trimmedRedirect,
      codeVerifier: verifier,
      codeChallenge: challenge,
    );
  }

  @override
  Future<AuthSession> completeGoogleOAuth({
    required SupabaseOAuthPending pending,
    required String authCode,
  }) async {
    final String trimmedCode = authCode.trim();
    if (trimmedCode.isEmpty) {
      throw const AuthException(
        'Google sign-in did not return an authorization code.',
      );
    }
    try {
      final Response<Map<String, Object?>> res =
          await ResilientHttpClient.runWithConnectionRetry(
            () => _dio.post<Map<String, Object?>>(
              '/auth/v1/token',
              queryParameters: <String, String>{'grant_type': 'pkce'},
              data: <String, String>{
                'auth_code': trimmedCode,
                'code_verifier': pending.codeVerifier,
              },
            ),
          );
      final AuthSession parsed = _parseAuthResponse(res.data ?? const {});
      final AuthSession session = await _enrichClinicMembership(parsed);
      await _persist(session);
      return session;
    } on DioException catch (e) {
      throw AuthException('Google sign-in failed: ${_extractError(e)}');
    }
  }

  @override
  Future<AuthSession> signInWithGoogleIdToken({
    required String idToken,
    String? accessToken,
    String? nonce,
  }) async {
    final String trimmedId = idToken.trim();
    if (trimmedId.isEmpty) {
      throw const AuthException('Google sign-in did not return an ID token.');
    }
    try {
      final Response<Map<String, Object?>> res =
          await ResilientHttpClient.runWithConnectionRetry(
            () => _dio.post<Map<String, Object?>>(
              '/auth/v1/token',
              queryParameters: <String, String>{'grant_type': 'id_token'},
              data: <String, String>{
                'provider': 'google',
                'id_token': trimmedId,
                if (accessToken != null && accessToken.trim().isNotEmpty)
                  'access_token': accessToken.trim(),
                if (nonce != null && nonce.trim().isNotEmpty)
                  'nonce': nonce.trim(),
              },
            ),
          );
      final AuthSession parsed = _parseAuthResponse(res.data ?? const {});
      final AuthSession session = await _enrichClinicMembership(parsed);
      await _persist(session);
      return session;
    } on DioException catch (e) {
      throw AuthException('Google sign-in failed: ${_extractError(e)}');
    }
  }

  @override
  Future<AuthSession?> refreshSession(AuthSession current) async {
    if (current.refreshToken == null || current.refreshToken!.isEmpty) {
      return null;
    }
    try {
      final Response<Map<String, Object?>> res =
          await ResilientHttpClient.runWithConnectionRetry(
            () => _dio.post<Map<String, Object?>>(
              '/auth/v1/token',
              queryParameters: <String, String>{'grant_type': 'refresh_token'},
              data: <String, String>{'refresh_token': current.refreshToken!},
            ),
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
          (meta['name'] as String?) ??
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

  /// Looks up the authenticated user's real clinic UUID and role from
  /// `public.clinic_members` (populated automatically by `on_auth_user_created`)
  /// when `app_metadata.clinic_id` is absent in the JWT.
  Future<AuthSession> _enrichClinicMembership(AuthSession base) async {
    if (base.clinicId.isNotEmpty ||
        base.accessToken == null ||
        base.userId.isEmpty) {
      return base;
    }
    try {
      final Response<List<Object?>> res =
          await ResilientHttpClient.runWithConnectionRetry(
            () => _dio.get<List<Object?>>(
              '/rest/v1/clinic_members',
              queryParameters: <String, String>{
                'profile_id': 'eq.${base.userId}',
                'is_active': 'eq.true',
                'deleted_at': 'is.null',
                'select': 'clinic_id,role,clinics(name)',
                'limit': '1',
              },
              options: Options(
                headers: <String, String>{
                  'Authorization': 'Bearer ${base.accessToken}',
                },
              ),
            ),
          );
      final List<Object?> rows = res.data ?? const <Object?>[];
      if (rows.isNotEmpty && rows.first is Map<String, Object?>) {
        final Map<String, Object?> row = rows.first! as Map<String, Object?>;
        final String? clinicId = row['clinic_id'] as String?;
        final String? rawRole = row['role'] as String?;
        final Map<String, Object?>? clinicObj =
            row['clinics'] as Map<String, Object?>?;
        final String? clinicName = clinicObj?['name'] as String?;
        final UserRole role = UserRole.values.firstWhere(
          (UserRole r) => r.value == rawRole,
          orElse: () => base.role,
        );
        if (clinicId != null && clinicId.isNotEmpty) {
          return AuthSession(
            userId: base.userId,
            email: base.email,
            fullName: base.fullName,
            clinicId: clinicId,
            clinicName: clinicName ?? base.clinicName,
            role: role,
            isOfflineLocalMode: false,
            accessToken: base.accessToken,
            refreshToken: base.refreshToken,
            expiresAt: base.expiresAt,
          );
        }
      }
    } catch (_) {
      // Safe fallback when offline or unit tests mock only GoTrue endpoints.
    }
    return base;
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
