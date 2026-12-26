import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/services/resilient_http_client.dart';
import '../../../core/services/secure_storage_service.dart';

/// Official OpenAI Sign in with ChatGPT (SIWC) OIDC endpoints and
/// open-source dynamic registration constants.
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
  static const String resourceIndicator = 'https://api.openai.com/v1';
  static const String dynamicClientId = 'dynamic_agent_client';
  static const String agentNameHint = 'P&O Clinical Studio';
  static const String loopbackHost = '127.0.0.1';
  static const String loopbackCallbackPath = '/auth/callback';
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
    this.extAgentHostId,
    required this.isDynamicRegistration,
    required this.state,
    required this.nonce,
    required this.codeVerifier,
    required this.codeChallenge,
    required this.authorizationUri,
  });

  final String clientId;
  final String redirectUri;
  final String? extAgentHostId;
  final bool isDynamicRegistration;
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

/// Public-client OAuth 2.0 + PKCE (`S256`) Sign in with ChatGPT service
/// supporting OpenAI's open-source dynamic client registration flow.
///
/// First-time sign-in uses `client_id=dynamic_agent_client` with a persistent
/// local `ext_agent_host_id` and `agent_name_hint` over a `127.0.0.1` loopback
/// redirect — no OpenAI form submission, custom domain, or client secret is
/// required. OpenAI issues a per-user `client_id` (`oaiapp_...`) in the
/// callback, which is persisted locally for subsequent sign-ins and token
/// refreshes.
class SiwcAuthService {
  SiwcAuthService({required SecureStorageService storage, Dio? dio})
    : _storage = storage,
      _useDnsPrewarm = dio == null,
      _dio =
          dio ??
          ResilientHttpClient.createDio(
            connectTimeout: const Duration(seconds: 20),
            receiveTimeout: const Duration(seconds: 25),
          );

  static const String _storageKey = 'po_clinical_siwc_session_v1';
  static const String _clientIdStorageKey = 'po_clinical_siwc_client_id_v1';
  static const String _hostIdStorageKey = 'po_clinical_siwc_host_id_v1';
  static const Uuid _uuid = Uuid();

  final SecureStorageService _storage;
  final bool _useDnsPrewarm;
  final Dio _dio;

  /// Generates a high-entropy RFC 7636 PKCE verifier (32 random bytes -> 43 chars base64url).
  static String generateVerifier({int byteLength = 32}) {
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

  static String _randomToken() => generateVerifier(byteLength: 32);

  /// Returns a stable installation-level `ext_agent_host_id` (`urn:uuid:...`),
  /// creating and persisting it before first use when `sendHostId` is enabled.
  Future<String> getOrCreateHostId() async {
    final String? existing = await _storage.read(key: _hostIdStorageKey);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing.trim();
    }
    final String created = 'urn:uuid:${_uuid.v4()}';
    await _storage.write(key: _hostIdStorageKey, value: created);
    return created;
  }

  /// Prepares an authorization request using either an explicit/saved issued
  /// `client_id` or `dynamic_agent_client` for first-time open-source signup.
  ///
  /// Matches OpenAI's official `@siwc/local` DevKit where `sendHostId` defaults
  /// to `false`.
  Future<SiwcPendingAuth> prepareAuthorization({
    required String redirectUri,
    String? explicitClientId,
    List<String> scopes = SiwcEndpoints.defaultScopes,
    bool sendHostId = false,
  }) async {
    final String? hostId = sendHostId ? await getOrCreateHostId() : null;
    final String? savedClientId = await readSavedClientId();
    final String trimmedExplicit = (explicitClientId ?? '').trim();
    final String resolvedClientId =
        trimmedExplicit.isNotEmpty
            ? trimmedExplicit
            : (savedClientId != null && savedClientId.trim().isNotEmpty
                ? savedClientId.trim()
                : SiwcEndpoints.dynamicClientId);
    return beginAuthorization(
      clientId: resolvedClientId,
      redirectUri: redirectUri,
      extAgentHostId: hostId,
      sendHostId: sendHostId,
      scopes: scopes,
    );
  }

  /// Starts a PKCE authorization request targeting OpenAI's official endpoint.
  ///
  /// When [clientId] is blank or `dynamic_agent_client`, includes
  /// `agent_name_hint` for initial open-source dynamic registration. Returning
  /// sign-ins with an issued `oaiapp_...` client ID omit `agent_name_hint`.
  /// Only includes `ext_agent_host_id` when [sendHostId] is `true`.
  SiwcPendingAuth beginAuthorization({
    String clientId = SiwcEndpoints.dynamicClientId,
    required String redirectUri,
    String? extAgentHostId,
    bool sendHostId = false,
    List<String> scopes = SiwcEndpoints.defaultScopes,
  }) {
    final String trimmedClient =
        clientId.trim().isEmpty
            ? SiwcEndpoints.dynamicClientId
            : clientId.trim();
    final String trimmedRedirect = redirectUri.trim();
    final String trimmedHostId = (extAgentHostId ?? '').trim();
    if (trimmedRedirect.isEmpty) {
      throw const AuthException(
        'Missing redirect URI for Sign in with ChatGPT authorization.',
      );
    }
    if (sendHostId && trimmedHostId.isEmpty) {
      throw const AuthException(
        'Missing ext_agent_host_id for Sign in with ChatGPT authorization.',
      );
    }

    final bool isDynamic = trimmedClient == SiwcEndpoints.dynamicClientId;
    final String state = _randomToken();
    final String nonce = _randomToken();
    final String verifier = generateVerifier();
    final String challenge = deriveCodeChallenge(verifier);

    final Map<String, String> params = <String, String>{
      'response_type': 'code',
      'client_id': trimmedClient,
      'redirect_uri': trimmedRedirect,
      'scope': scopes.join(' '),
      'resource': SiwcEndpoints.resourceIndicator,
      if (sendHostId && trimmedHostId.isNotEmpty)
        'ext_agent_host_id': trimmedHostId,
      'state': state,
      'nonce': nonce,
      'code_challenge': challenge,
      'code_challenge_method': 'S256',
      if (isDynamic) 'agent_name_hint': SiwcEndpoints.agentNameHint,
    };

    final Uri authUri = Uri.parse(
      SiwcEndpoints.authorizationEndpoint,
    ).replace(queryParameters: params);

    return SiwcPendingAuth(
      clientId: trimmedClient,
      redirectUri: trimmedRedirect,
      extAgentHostId: sendHostId ? trimmedHostId : null,
      isDynamicRegistration: isDynamic,
      state: state,
      nonce: nonce,
      codeVerifier: verifier,
      codeChallenge: challenge,
      authorizationUri: authUri,
    );
  }

  /// Extracts `code`, `state`, `client_id`, and error fields from a full
  /// callback URL or raw authorization code string.
  static ({
    String code,
    String? state,
    String? clientId,
    String? error,
    String? errorDescription,
  })
  parseCallbackInput(String input) {
    final String trimmed = input.trim();
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri != null &&
        (uri.queryParameters.containsKey('code') ||
            uri.queryParameters.containsKey('error'))) {
      return (
        code: uri.queryParameters['code'] ?? '',
        state: uri.queryParameters['state'],
        clientId: uri.queryParameters['client_id'],
        error: uri.queryParameters['error'],
        errorDescription: uri.queryParameters['error_description'],
      );
    }
    return (
      code: trimmed,
      state: null,
      clientId: null,
      error: null,
      errorDescription: null,
    );
  }

  /// Exchanges an authorization code using PKCE `code_verifier` (no client secret).
  ///
  /// For dynamic registration, [returnedClientId] MUST supply the issued
  /// `oaiapp_...` client ID returned by OpenAI in the callback.
  ///
  /// Fires the single-use `authorization_code` POST **immediately** (0ms delay
  /// after callback receipt). Only falls back to [waitForForegroundOnPreConnectError]
  /// if a **pre-connect** network error occurs (`response == null`, socket/DNS
  /// failure where the server never received the code). Never retries HTTP
  /// responses, `receiveTimeout`, or `sendTimeout`.
  Future<SiwcSession> completeAuthorization({
    required SiwcPendingAuth pending,
    required String code,
    required String returnedState,
    String? returnedClientId,
    Future<void> Function()? waitForForegroundOnPreConnectError,
    DateTime? callbackReceivedAt,
    List<String> callbackQueryKeys = const <String>[],
    String? callbackScope,
    String? tokenEndpointOverride,
  }) async {
    if (returnedState != pending.state) {
      throw const AuthException(
        'OAuth state mismatch — aborting sign-in to protect against CSRF.',
      );
    }
    final String effectiveClientId =
        (returnedClientId != null && returnedClientId.trim().isNotEmpty)
            ? returnedClientId.trim()
            : pending.clientId;
    if (effectiveClientId.isEmpty ||
        effectiveClientId == SiwcEndpoints.dynamicClientId) {
      throw const AuthException(
        'OpenAI callback did not return an issued client_id — cannot exchange '
        'code with dynamic_agent_client.',
      );
    }

    // Persist the issued client_id BEFORE exchanging the single-use code so
    // retries do not create duplicate dynamic app registrations (matching @siwc/local).
    await saveClientId(effectiveClientId);

    final String trimmedCode = code.trim();
    final String endpoint =
        tokenEndpointOverride ?? SiwcEndpoints.tokenEndpoint;
    final Map<String, String> formData = <String, String>{
      'grant_type': 'authorization_code',
      'client_id': effectiveClientId,
      'code': trimmedCode,
      'redirect_uri': pending.redirectUri,
      'code_verifier': pending.codeVerifier,
      'resource': SiwcEndpoints.resourceIndicator,
    };
    final String encodedBody = Uri(queryParameters: formData).query;
    final int delayMs =
        callbackReceivedAt == null
            ? -1
            : DateTime.now()
                .toUtc()
                .difference(callbackReceivedAt)
                .inMilliseconds;
    bool retriedAfterForeground = false;

    String buildDiag() {
      final String trimmedCbClient = (returnedClientId ?? '').trim();
      final String cbClientDiag =
          trimmedCbClient.isEmpty
              ? 'none'
              : (trimmedCbClient.length > 10
                  ? '${trimmedCbClient.substring(0, 10)}...len=${trimmedCbClient.length}'
                  : '$trimmedCbClient(len=${trimmedCbClient.length})');
      final int port = Uri.tryParse(pending.redirectUri)?.port ?? 0;
      return 'mode=${pending.isDynamicRegistration ? 'dynamic' : 'saved'} '
          'cb_client=$cbClientDiag '
          'cb_keys=[${callbackQueryKeys.join(',')}] '
          'cb_scope=${callbackScope ?? 'none'} '
          'code_len=${trimmedCode.length} '
          'delay_ms=$delayMs '
          'fg_retry=$retriedAfterForeground '
          'port=$port';
    }

    Future<Response<Map<String, Object?>>> sendTokenPost() {
      return _dio.post<Map<String, Object?>>(
        endpoint,
        data: encodedBody,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/x-www-form-urlencoded',
          },
        ),
      );
    }

    try {
      Response<Map<String, Object?>> res;
      try {
        // Immediate 0ms POST while the single-use code is fresh.
        res = await sendTokenPost();
      } on DioException catch (e) {
        if (!_isPreConnectError(e) ||
            waitForForegroundOnPreConnectError == null) {
          rethrow;
        }
        retriedAfterForeground = true;
        await waitForForegroundOnPreConnectError();
        if (_useDnsPrewarm) {
          await _prewarmAuthHost();
        }
        res = await sendTokenPost();
      }

      final SiwcSession session = _parseTokenResponse(
        res.data ?? const <String, Object?>{},
        clientId: effectiveClientId,
        expectedNonce: pending.nonce,
        requestedScopes: SiwcEndpoints.defaultScopes,
      );
      await _persist(session);
      return session;
    } on DioException catch (e) {
      throw AuthException(
        'ChatGPT sign-in failed: ${_extractError(e, diagnosticSummary: buildDiag())}',
      );
    }
  }

  static bool _isPreConnectError(DioException e) {
    if (e.response != null) return false;
    return e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.error is SocketException;
  }

  Future<void> _prewarmAuthHost() async {
    const String host = 'auth.openai.com';
    try {
      final List<InternetAddress> addresses = await InternetAddress.lookup(
        host,
      ).timeout(const Duration(seconds: 3));
      if (addresses.isNotEmpty) return;
    } catch (_) {
      // Fall through to DoH warm-up.
    }
    try {
      await DohResolver.resolve(host);
    } catch (_) {
      // Best-effort only; never block sign-in if warm-up fails.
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

  /// Saves the issued SIWC Client ID (`oaiapp_...`) for returning sign-ins.
  Future<void> saveClientId(String clientId) async {
    await _storage.write(key: _clientIdStorageKey, value: clientId.trim());
  }

  Future<String?> readSavedClientId() {
    return _storage.read(key: _clientIdStorageKey);
  }

  /// Clears only the saved issued `client_id` so the user can re-register with
  /// another ChatGPT account/workspace while keeping `ext_agent_host_id` intact.
  Future<void> clearSavedClientId() {
    return _storage.delete(key: _clientIdStorageKey);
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
      final Map<String, String> formData = <String, String>{
        'grant_type': 'refresh_token',
        'client_id': current.clientId,
        'refresh_token': current.refreshToken!,
        'resource': SiwcEndpoints.resourceIndicator,
      };
      final String encodedBody = Uri(queryParameters: formData).query;
      final Response<Map<String, Object?>> res =
          await ResilientHttpClient.runWithConnectionRetry(
            () => _dio.post<Map<String, Object?>>(
              SiwcEndpoints.tokenEndpoint,
              data: encodedBody,
              options: Options(
                contentType: Headers.formUrlEncodedContentType,
                headers: const <String, String>{'Accept': 'application/json'},
              ),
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

  /// Revokes local SIWC session tokens from secure storage.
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

  String _extractError(DioException e, {String? diagnosticSummary}) {
    final int? statusCode = e.response?.statusCode;
    final String? requestId = e.response?.headers.value('x-request-id');
    final Object? raw = e.response?.data;
    Map<String, Object?>? body;
    if (raw is Map<String, Object?>) {
      body = raw;
    } else if (raw is String && raw.trim().isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map<String, Object?>) body = decoded;
      } catch (_) {
        // leave body null
      }
    }

    final StringBuffer buf = StringBuffer();
    if (body != null) {
      final String errorCode = (body['error'] as String?)?.trim() ?? '';
      final String errorReason =
          (body['error_reason'] as String?)?.trim() ?? '';
      final Object? detailRaw = body['detail'];
      final String errorDesc =
          ((body['error_description'] ??
                      (detailRaw is String ? detailRaw : null) ??
                      body['message'])
                  as String?)
              ?.trim() ??
          '';

      if (errorCode.isNotEmpty) {
        buf.write(errorCode);
      }
      if (errorReason.isNotEmpty) {
        buf.write(buf.isNotEmpty ? ' ($errorReason)' : errorReason);
      }
      if (errorDesc.isNotEmpty) {
        buf.write(buf.isNotEmpty ? ': $errorDesc' : errorDesc);
      }
      if (errorCode == 'invalid_grant') {
        buf.write(
          ' (The one-time sign-in code expired, was already used, or the saved '
          'app registration is stale. Tap "Reset registration" and try again.)',
        );
      }
    }

    if (buf.isEmpty) {
      buf.write(e.message ?? 'Network error');
    }
    if (statusCode != null) {
      buf.write(' [http: $statusCode]');
    }
    if (requestId != null && requestId.trim().isNotEmpty) {
      buf.write(' [request-id: ${requestId.trim()}]');
    }
    if (diagnosticSummary != null && diagnosticSummary.trim().isNotEmpty) {
      buf.write('\nDiag: ${diagnosticSummary.trim()}');
    }
    return buf.toString();
  }
}
