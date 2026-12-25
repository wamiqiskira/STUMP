import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/services/secure_storage_service.dart';

/// Official OpenAI Sign in with ChatGPT (SIWC) OIDC endpoints.
class SiwcEndpoints {
  SiwcEndpoints._();

  static const String issuer = 'https://auth.openai.com';
  static const String discoveryUrl =
      'https://auth.openai.com/.well-known/openid-configuration';
  static const String authorizationEndpoint =
      'https://auth.openai.com/api/accounts/authorize';
  static const String tokenEndpoint =
      'https://auth.openai.com/api/accounts/oauth/token';
  static const String jwksUri = 'https://auth.openai.com/.well-known/jwks.json';
  static const String tokenSharingScope = 'chatgpt.tokens.use.direct';

  static const List<String> defaultScopes = <String>[
    'openid',
    'profile',
    'email',
    'offline_access',
    'resource.invoke',
    tokenSharingScope,
  ];
}

/// Ephemeral PKCE state held in memory for a single SIWC authorization attempt.
class SiwcPendingAuth {
  const SiwcPendingAuth({
    required this.clientId,
    required this.redirectUri,
    required this.state,
    required this.nonce,
    required this.codeVerifier,
    required this.codeChallenge,
    required this.authorizationUri,
  });

  final String clientId;
  final String redirectUri;
  final String state;
  final String nonce;
  final String codeVerifier;
  final String codeChallenge;
  final Uri authorizationUri;
}

/// Encrypted ChatGPT OAuth session for Bring Your Own ChatGPT token sharing.
class SiwcSession {
  const SiwcSession({
    required this.clientId,
    required this.accessToken,
    required this.expiresAt,
    required this.grantedScopes,
    this.refreshToken,
    this.idToken,
    this.userId,
    this.email,
    this.displayName,
  });

  final String clientId;
  final String accessToken;
  final String? refreshToken;
  final String? idToken;
  final DateTime expiresAt;
  final List<String> grantedScopes;
  final String? userId;
  final String? email;
  final String? displayName;

  bool get hasTokenSharingScope =>
      grantedScopes.contains(SiwcEndpoints.tokenSharingScope);

  bool get isExpiredOrExpiringSoon => DateTime.now().toUtc().isAfter(
    expiresAt.subtract(const Duration(seconds: 60)),
  );

  Map<String, Object?> toStorageJson() => <String, Object?>{
    'clientId': clientId,
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'idToken': idToken,
    'expiresAt': expiresAt.toUtc().toIso8601String(),
    'grantedScopes': grantedScopes,
    'userId': userId,
    'email': email,
    'displayName': displayName,
  };

  factory SiwcSession.fromStorageJson(Map<String, Object?> json) {
    final List<Object?> scopesRaw =
        (json['grantedScopes'] as List<Object?>?) ?? const <Object?>[];
    return SiwcSession(
      clientId: (json['clientId'] as String?) ?? '',
      accessToken: (json['accessToken'] as String?) ?? '',
      refreshToken: json['refreshToken'] as String?,
      idToken: json['idToken'] as String?,
      expiresAt:
          DateTime.tryParse((json['expiresAt'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      grantedScopes: scopesRaw.map((Object? e) => e.toString()).toList(),
      userId: json['userId'] as String?,
      email: json['email'] as String?,
      displayName: json['displayName'] as String?,
    );
  }
}

/// Public-client OAuth 2.0 + PKCE (`S256`) Sign in with ChatGPT service.
///
/// Zero client secrets or permanent OpenAI API keys are stored in the APK.
/// Tokens live encrypted inside OS Keystore / Keychain (`FlutterSecureStorage`).
class SiwcAuthService {
  SiwcAuthService({required SecureStorageService storage, Dio? dio})
    : _storage = storage,
      _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 20),
            ),
          );

  static const String _storageKey = 'po_clinical_siwc_session_v1';
  static const String _clientIdStorageKey = 'po_clinical_siwc_client_id_v1';

  final SecureStorageService _storage;
  final Dio _dio;

  /// Generates a high-entropy RFC 7636 PKCE verifier.
  static String generateVerifier({int byteLength = 64}) {
    final Random rng = Random.secure();
    final List<int> bytes = List<int>.generate(
      byteLength,
      (_) => rng.nextInt(256),
    );
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  /// Derives `S256` PKCE code challenge from a verifier.
  static String deriveCodeChallenge(String codeVerifier) {
    final Digest digest = sha256.convert(ascii.encode(codeVerifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  static String _randomToken() => generateVerifier(byteLength: 24);

  /// Starts a PKCE authorization request targeting OpenAI's official endpoint.
  SiwcPendingAuth beginAuthorization({
    required String clientId,
    required String redirectUri,
    List<String> scopes = SiwcEndpoints.defaultScopes,
  }) {
    final String trimmedClient = clientId.trim();
    if (trimmedClient.isEmpty) {
      throw const AuthException(
        'Enter your registered OpenAI SIWC Client ID (starts with oaiapp_).',
      );
    }
    final String state = _randomToken();
    final String nonce = _randomToken();
    final String verifier = generateVerifier();
    final String challenge = deriveCodeChallenge(verifier);

    final Uri authUri = Uri.parse(SiwcEndpoints.authorizationEndpoint).replace(
      queryParameters: <String, String>{
        'response_type': 'code',
        'client_id': trimmedClient,
        'redirect_uri': redirectUri.trim(),
        'scope': scopes.join(' '),
        'state': state,
        'nonce': nonce,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
      },
    );

    return SiwcPendingAuth(
      clientId: trimmedClient,
      redirectUri: redirectUri.trim(),
      state: state,
      nonce: nonce,
      codeVerifier: verifier,
      codeChallenge: challenge,
      authorizationUri: authUri,
    );
  }

  /// Extracts `code` and `state` from a full callback URL or raw code string.
  static ({String code, String? state}) parseCallbackInput(String input) {
    final String trimmed = input.trim();
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri != null && uri.queryParameters.containsKey('code')) {
      return (
        code: uri.queryParameters['code']!,
        state: uri.queryParameters['state'],
      );
    }
    return (code: trimmed, state: null);
  }

  /// Exchanges an authorization code using PKCE `code_verifier` (no client secret).
  Future<SiwcSession> completeAuthorization({
    required SiwcPendingAuth pending,
    required String code,
    required String returnedState,
  }) async {
    if (returnedState != pending.state) {
      throw const AuthException(
        'OAuth state mismatch — aborting sign-in to protect against CSRF.',
      );
    }
    try {
      final Response<Map<String, Object?>> res = await _dio
          .post<Map<String, Object?>>(
            SiwcEndpoints.tokenEndpoint,
            data: <String, String>{
              'grant_type': 'authorization_code',
              'client_id': pending.clientId,
              'code': code.trim(),
              'redirect_uri': pending.redirectUri,
              'code_verifier': pending.codeVerifier,
            },
            options: Options(
              contentType: Headers.formUrlEncodedContentType,
              headers: const <String, String>{'Accept': 'application/json'},
            ),
          );
      final SiwcSession session = _parseTokenResponse(
        res.data ?? const <String, Object?>{},
        clientId: pending.clientId,
        expectedNonce: pending.nonce,
        requestedScopes: SiwcEndpoints.defaultScopes,
      );
      await _persist(session);
      await saveClientId(pending.clientId);
      return session;
    } on DioException catch (e) {
      throw AuthException('ChatGPT sign-in failed: ${_extractError(e)}');
    }
  }

  /// Restores stored SIWC session from OS Keystore / Keychain.
  Future<SiwcSession?> restoreSession() async {
    final String? raw = await _storage.read(key: _storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        return SiwcSession.fromStorageJson(decoded);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  /// Saves the public SIWC Client ID (`oaiapp_...`) for convenient reuse.
  Future<void> saveClientId(String clientId) async {
    await _storage.write(key: _clientIdStorageKey, value: clientId.trim());
  }

  Future<String?> readSavedClientId() {
    return _storage.read(key: _clientIdStorageKey);
  }

  /// Returns a valid Bearer token, rotating the 30-day refresh token when needed.
  Future<String?> getValidAccessToken() async {
    final SiwcSession? current = await restoreSession();
    if (current == null) return null;
    if (!current.isExpiredOrExpiringSoon) return current.accessToken;
    if (current.refreshToken == null || current.refreshToken!.isEmpty) {
      await disconnect();
      return null;
    }
    final SiwcSession? refreshed = await refreshSession(current);
    return refreshed?.accessToken;
  }

  /// Redeems a rotating refresh token for a fresh access token & replacement refresh token.
  Future<SiwcSession?> refreshSession(SiwcSession current) async {
    if (current.refreshToken == null || current.refreshToken!.isEmpty) {
      return null;
    }
    try {
      final Response<Map<String, Object?>> res = await _dio
          .post<Map<String, Object?>>(
            SiwcEndpoints.tokenEndpoint,
            data: <String, String>{
              'grant_type': 'refresh_token',
              'client_id': current.clientId,
              'refresh_token': current.refreshToken!,
            },
            options: Options(
              contentType: Headers.formUrlEncodedContentType,
              headers: const <String, String>{'Accept': 'application/json'},
            ),
          );
      final SiwcSession refreshed = _parseTokenResponse(
        res.data ?? const <String, Object?>{},
        clientId: current.clientId,
        fallbackRefreshToken: current.refreshToken,
        fallbackUserId: current.userId,
        fallbackEmail: current.email,
        fallbackDisplayName: current.displayName,
        requestedScopes: current.grantedScopes,
      );
      await _persist(refreshed);
      return refreshed;
    } on DioException {
      await disconnect();
      return null;
    }
  }

  /// Revokes local SIWC credentials from secure storage.
  Future<void> disconnect() {
    return _storage.delete(key: _storageKey);
  }

  SiwcSession _parseTokenResponse(
    Map<String, Object?> data, {
    required String clientId,
    required List<String> requestedScopes,
    String? expectedNonce,
    String? fallbackRefreshToken,
    String? fallbackUserId,
    String? fallbackEmail,
    String? fallbackDisplayName,
  }) {
    final String accessToken = (data['access_token'] as String?) ?? '';
    if (accessToken.isEmpty) {
      throw const AuthException('Token endpoint returned empty access_token.');
    }
    final int expiresIn = (data['expires_in'] as num?)?.toInt() ?? 3600;
    final String? idToken = data['id_token'] as String?;
    final String scopeRaw = (data['scope'] as String?) ?? '';
    final List<String> scopes =
        scopeRaw.trim().isNotEmpty
            ? scopeRaw.trim().split(RegExp(r'\s+'))
            : requestedScopes;

    final Map<String, Object?> claims = _decodeJwtPayload(idToken);
    if (expectedNonce != null &&
        claims.containsKey('nonce') &&
        claims['nonce'] != expectedNonce) {
      throw const AuthException('OIDC ID token nonce mismatch.');
    }

    return SiwcSession(
      clientId: clientId,
      accessToken: accessToken,
      refreshToken: (data['refresh_token'] as String?) ?? fallbackRefreshToken,
      idToken: idToken,
      expiresAt: DateTime.now().toUtc().add(Duration(seconds: expiresIn)),
      grantedScopes: scopes,
      userId: (claims['sub'] as String?) ?? fallbackUserId,
      email: (claims['email'] as String?) ?? fallbackEmail,
      displayName: (claims['name'] as String?) ?? fallbackDisplayName,
    );
  }

  Map<String, Object?> _decodeJwtPayload(String? jwt) {
    if (jwt == null || jwt.isEmpty) return const <String, Object?>{};
    final List<String> parts = jwt.split('.');
    if (parts.length < 2) return const <String, Object?>{};
    try {
      final String normalized = base64Url.normalize(parts[1]);
      final String decoded = utf8.decode(base64Url.decode(normalized));
      final Object? parsed = jsonDecode(decoded);
      if (parsed is Map<String, Object?>) return parsed;
    } catch (_) {
      // ignore malformed claims
    }
    return const <String, Object?>{};
  }

  Future<void> _persist(SiwcSession session) {
    return _storage.write(
      key: _storageKey,
      value: jsonEncode(session.toStorageJson()),
    );
  }

  String _extractError(DioException e) {
    final Object? body = e.response?.data;
    if (body is Map<String, Object?>) {
      final Object? msg =
          body['error_description'] ?? body['error'] ?? body['message'];
      if (msg != null) return msg.toString();
    }
    return e.message ?? 'Network error';
  }
}
