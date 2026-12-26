import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/core/errors/app_exception.dart';
import 'package:po_clinical_studio/core/services/resilient_http_client.dart';
import 'package:po_clinical_studio/core/services/secure_storage_service.dart';
import 'package:po_clinical_studio/features/ai_assistant/data/ai_gateway_service.dart';
import 'package:po_clinical_studio/features/ai_assistant/data/siwc_ai_gateway_service.dart';
import 'package:po_clinical_studio/features/ai_assistant/data/siwc_auth_service.dart';
import 'package:po_clinical_studio/features/ai_assistant/data/siwc_loopback_server.dart';
import 'package:po_clinical_studio/features/ai_assistant/domain/ai_models.dart';

class _MemStorage extends SecureStorageService {
  final Map<String, String> map = <String, String>{};

  @override
  Future<void> write({required String key, required String value}) async {
    map[key] = value;
  }

  @override
  Future<String?> read({required String key}) async => map[key];

  @override
  Future<void> delete({required String key}) async {
    map.remove(key);
  }
}

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => handler(options);
}

String _fakeJwt(Map<String, Object?> payload) {
  final String hdr = base64UrlEncode(
    utf8.encode('{"alg":"RS256"}'),
  ).replaceAll('=', '');
  final String body = base64UrlEncode(
    utf8.encode(jsonEncode(payload)),
  ).replaceAll('=', '');
  return '$hdr.$body.sig';
}

void main() {
  test(
    'PKCE S256 matches RFC 7636 vector and prepares dynamic_agent_client auth URL',
    () async {
      const String rfcVerifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
      const String expectedChallenge =
          'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';
      expect(
        SiwcAuthService.deriveCodeChallenge(rfcVerifier),
        expectedChallenge,
      );

      final _MemStorage storage = _MemStorage();
      final SiwcAuthService auth = SiwcAuthService(storage: storage);
      final SiwcPendingAuth pending = await auth.prepareAuthorization(
        redirectUri: 'http://127.0.0.1:43210/auth/callback',
      );
      expect(pending.isDynamicRegistration, isTrue);
      // Matches official @siwc/local DevKit: sendHostId defaults to false.
      expect(pending.extAgentHostId, isNull);
      expect(pending.codeVerifier.length, 43);
      expect(
        pending.authorizationUri.toString(),
        startsWith('https://auth.openai.com/api/accounts/authorize?'),
      );
      final Map<String, String> q = pending.authorizationUri.queryParameters;
      expect(q['client_id'], 'dynamic_agent_client');
      expect(q['agent_name_hint'], 'P&O Clinical Studio');
      expect(q.containsKey('ext_agent_host_id'), isFalse);
      expect(q['resource'], 'https://api.openai.com/v1');
      expect(q['redirect_uri'], 'http://127.0.0.1:43210/auth/callback');
      expect(q['code_challenge_method'], 'S256');
      expect(q['scope'], contains('chatgpt.tokens.use.direct'));

      // Opt-in sendHostId: true includes persistent urn:uuid:...
      final SiwcPendingAuth withHost = await auth.prepareAuthorization(
        redirectUri: 'http://127.0.0.1:43210/auth/callback',
        sendHostId: true,
      );
      expect(withHost.extAgentHostId, startsWith('urn:uuid:'));
      expect(
        withHost.authorizationUri.queryParameters['ext_agent_host_id'],
        withHost.extAgentHostId,
      );
    },
  );

  test(
    'loopback server binds 127.0.0.1, rejects mismatched state without closing, emits replaceState, and closes on valid callback',
    () async {
      final SiwcLoopbackServer server = await SiwcLoopbackServer.start();
      server.setExpectedState('st-abc');
      expect(
        server.redirectUri,
        matches(RegExp(r'^http://127\.0\.0\.1:\d+/auth/callback$')),
      );

      final Future<SiwcCallbackResult> cbFuture = server.waitForCallback();
      final HttpClient client = HttpClient();
      try {
        final HttpClientRequest faviconReq = await client.getUrl(
          Uri.parse('http://127.0.0.1:${server.port}/favicon.ico'),
        );
        final HttpClientResponse faviconRes = await faviconReq.close();
        expect(faviconRes.statusCode, HttpStatus.notFound);
        await faviconRes.drain<void>();

        // Mismatched state returns HTTP 400 and keeps listener open.
        final HttpClientRequest badStateReq = await client.getUrl(
          Uri.parse(
            '${server.redirectUri}?code=evil&state=wrong-state&client_id=oaiapp_bad',
          ),
        );
        final HttpClientResponse badStateRes = await badStateReq.close();
        expect(badStateRes.statusCode, HttpStatus.badRequest);
        expect(
          badStateRes.headers.value(HttpHeaders.cacheControlHeader),
          'no-store',
        );
        expect(badStateRes.headers.value('referrer-policy'), 'no-referrer');
        await badStateRes.drain<void>();
        expect(server.isClosed, isFalse);

        final HttpClientRequest req = await client.getUrl(
          Uri.parse(
            '${server.redirectUri}?code=code-123&state=st-abc&client_id=oaiapp_dyn999',
          ),
        );
        final HttpClientResponse res = await req.close();
        expect(res.statusCode, HttpStatus.ok);
        expect(res.headers.value(HttpHeaders.cacheControlHeader), 'no-store');
        expect(res.headers.value('referrer-policy'), 'no-referrer');
        final String html = await utf8.decodeStream(res);
        expect(html, contains('ChatGPT connected'));
        expect(
          html,
          contains('history.replaceState(null, "", "/auth/complete");'),
        );

        final SiwcCallbackResult cb = await cbFuture;
        expect(cb.code, 'code-123');
        expect(cb.state, 'st-abc');
        expect(cb.clientId, 'oaiapp_dyn999');
        expect(cb.hasError, isFalse);
        expect(server.isClosed, isTrue);
      } finally {
        client.close(force: true);
        await server.close();
      }
    },
  );

  test(
    'rejects OAuth callback on state mismatch and rejects unissued dynamic_agent_client',
    () async {
      final SiwcAuthService auth = SiwcAuthService(storage: _MemStorage());
      final SiwcPendingAuth pending = await auth.prepareAuthorization(
        redirectUri: 'http://127.0.0.1:43211/auth/callback',
      );
      await expectLater(
        () => auth.completeAuthorization(
          pending: pending,
          code: 'auth-code-1',
          returnedState: 'wrong-state',
          returnedClientId: 'oaiapp_dyn999',
        ),
        throwsA(isA<AuthException>()),
      );
      await expectLater(
        () => auth.completeAuthorization(
          pending: pending,
          code: 'auth-code-1',
          returnedState: pending.state,
          returnedClientId: 'dynamic_agent_client',
        ),
        throwsA(isA<AuthException>()),
      );
      await expectLater(
        () => auth.completeAuthorization(
          pending: pending,
          code: 'auth-code-1',
          returnedState: pending.state,
        ),
        throwsA(isA<AuthException>()),
      );
    },
  );

  test(
    'persists returned client_id before token exchange and surfaces error + error_description',
    () async {
      final _MemStorage storage = _MemStorage();
      String? capturedRawBody;
      final Dio failDio = Dio();
      failDio.httpClientAdapter = _MockAdapter((RequestOptions opts) {
        capturedRawBody = opts.data?.toString();
        throw DioException(
          requestOptions: opts,
          type: DioExceptionType.badResponse,
          response: Response<Map<String, Object?>>(
            requestOptions: opts,
            statusCode: 400,
            headers: Headers.fromMap(<String, List<String>>{
              'x-request-id': <String>['req-test-42'],
            }),
            data: const <String, Object?>{
              'error': 'invalid_grant',
              'error_description': 'Authorization code expired',
            },
          ),
        );
      });
      final SiwcAuthService auth = SiwcAuthService(
        storage: storage,
        dio: failDio,
      );
      final SiwcPendingAuth pending = await auth.prepareAuthorization(
        redirectUri: 'http://127.0.0.1:43219/auth/callback',
      );
      await expectLater(
        () => auth.completeAuthorization(
          pending: pending,
          code: 'one-shot-code',
          returnedState: pending.state,
          returnedClientId: 'oaiapp_persisted123',
        ),
        throwsA(
          predicate<Object>(
            (Object e) =>
                e is AuthException &&
                e.message.contains('invalid_grant') &&
                e.message.contains('Authorization code expired') &&
                e.message.contains('req-test-42') &&
                e.message.contains('Reset registration'),
          ),
        ),
      );
      expect(
        capturedRawBody,
        startsWith(
          'grant_type=authorization_code&client_id=oaiapp_persisted123',
        ),
      );
      // Saved even though the token exchange failed.
      expect(await auth.readSavedClientId(), 'oaiapp_persisted123');
    },
  );

  test(
    'exchanges issued client_id, reuses it without agent_name_hint, refreshes, and calls streaming /v1/responses',
    () async {
      final _MemStorage storage = _MemStorage();
      final List<Map<String, String>> tokenBodies = <Map<String, String>>[];
      late SiwcPendingAuth pendingRef;

      final Dio authDio = Dio();
      authDio.httpClientAdapter = _MockAdapter((RequestOptions opts) {
        final String encoded = opts.data as String;
        final Map<String, String> payload = Uri.splitQueryString(encoded);
        tokenBodies.add(payload);
        final bool isRefresh = payload['grant_type'] == 'refresh_token';
        return ResponseBody.fromString(
          jsonEncode(<String, Object?>{
            'access_token': isRefresh ? 'siwc-access-v2' : 'siwc-access-v1',
            'refresh_token': isRefresh ? 'siwc-refresh-v2' : 'siwc-refresh-v1',
            'id_token': _fakeJwt(<String, Object?>{
              'sub': 'chatgpt-u1',
              'email': 'clinician@chatgpt.example',
              'name': 'Dr. Priya',
              'nonce': pendingRef.nonce,
            }),
            'expires_in': 3600,
            'scope':
                'openid profile email offline_access resource.invoke chatgpt.tokens.use.direct',
          }),
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>['application/json'],
          },
        );
      });

      final SiwcAuthService auth = SiwcAuthService(
        storage: storage,
        dio: authDio,
      );
      pendingRef = await auth.prepareAuthorization(
        redirectUri: 'http://127.0.0.1:43212/auth/callback',
        sendHostId: true,
      );
      final String? firstHostId = pendingRef.extAgentHostId;

      final SiwcSession session = await auth.completeAuthorization(
        pending: pendingRef,
        code: 'code-123',
        returnedState: pendingRef.state,
        returnedClientId: 'oaiapp_dyn999',
      );
      expect(session.clientId, 'oaiapp_dyn999');
      expect(session.email, 'clinician@chatgpt.example');
      expect(session.hasTokenSharingScope, isTrue);
      expect(tokenBodies.first['client_id'], 'oaiapp_dyn999');
      expect(tokenBodies.first['resource'], 'https://api.openai.com/v1');

      // Returning sign-in reuses issued client_id, keeps host ID, omits agent_name_hint.
      final SiwcPendingAuth returning = await auth.prepareAuthorization(
        redirectUri: 'http://127.0.0.1:54321/auth/callback',
        sendHostId: true,
      );
      expect(returning.isDynamicRegistration, isFalse);
      expect(returning.clientId, 'oaiapp_dyn999');
      expect(returning.extAgentHostId, firstHostId);
      expect(
        returning.authorizationUri.queryParameters.containsKey(
          'agent_name_hint',
        ),
        isFalse,
      );

      final SiwcSession? rotated = await auth.refreshSession(session);
      expect(rotated?.accessToken, 'siwc-access-v2');
      expect(rotated?.refreshToken, 'siwc-refresh-v2');
      expect(tokenBodies[1]['resource'], 'https://api.openai.com/v1');
      expect(tokenBodies.length, 2);

      int modelCalls = 0;
      int responseCalls = 0;
      String? lastAuthHeader;
      Map<String, Object?>? lastRequestBody;
      final String jsonDraft =
          '```json\n${jsonEncode(<String, Object?>{
            'chief_complaint': 'Medial socket pressure',
            'unanswered_questions': <String>['Exact wear hours/day'],
            'contradictions': <String>[],
          })}\n```';
      final String sseBody = [
        'event: response.output_text.delta',
        'data: ${jsonEncode(<String, Object?>{'type': 'response.output_text.delta', 'delta': jsonDraft.substring(0, 24)})}',
        '',
        'event: response.output_text.delta',
        'data: ${jsonEncode(<String, Object?>{'type': 'response.output_text.delta', 'delta': jsonDraft.substring(24)})}',
        '',
        'event: response.completed',
        'data: ${jsonEncode(<String, Object?>{'type': 'response.completed', 'response': <String, Object?>{}})}',
        '',
      ].join('\n');

      final Dio apiDio = Dio(BaseOptions(baseUrl: 'https://api.openai.com'));
      apiDio.httpClientAdapter = _MockAdapter((RequestOptions opts) {
        lastAuthHeader = opts.headers['Authorization']?.toString();
        if (opts.path == '/v1/models') {
          modelCalls++;
          return ResponseBody.fromString(
            jsonEncode(<String, Object?>{
              'models': <Object?>[
                <String, Object?>{
                  'slug': 'hidden-model',
                  'visibility': 'hidden',
                },
                <String, Object?>{
                  'slug': 'gpt-5-clinical-test',
                  'visibility': 'list',
                },
              ],
            }),
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        responseCalls++;
        lastRequestBody = Map<String, Object?>.from(
          opts.data as Map<String, Object?>,
        );
        return ResponseBody.fromString(
          sseBody,
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>['text/event-stream'],
          },
        );
      });

      final SiwcChatGptAiGatewayService gateway = SiwcChatGptAiGatewayService(
        authService: auth,
        dio: apiDio,
      );
      final AiExtractionResult result = await gateway.extractHistory(
        clinicId: 'c-1',
        accessToken: '',
        sessionId: 's-1',
        language: AiLanguage.en,
        protocolTitle: 'BK Prosthetic',
        transcript: 'PATIENT: Medial socket pressure.',
      );
      expect(modelCalls, 1);
      expect(responseCalls, 1);
      expect(lastAuthHeader, 'Bearer siwc-access-v2');
      expect(lastRequestBody?['model'], 'gpt-5-clinical-test');
      expect(lastRequestBody?['store'], isFalse);
      expect(lastRequestBody?['stream'], isTrue);
      // Matches official @siwc/local DevKit: omit text.format json_object hint.
      expect(lastRequestBody?.containsKey('text'), isFalse);
      expect(result.providerMode, 'chatgpt_siwc');
      expect(result.creditsCharged, 0);
      expect(result.draft.chiefComplaint, 'Medial socket pressure');
      expect(result.draft.surgicalHistory, isEmpty);

      // SSE failure event throws cleanly.
      expect(
        () => SiwcChatGptAiGatewayService.parseResponsesPayload(
          'data: ${jsonEncode(<String, Object?>{
            'type': 'response.failed',
            'response': <String, Object?>{
              'error': <String, Object?>{'code': 'rate_limit_exceeded'},
            },
          })}\n',
        ),
        throwsA(isA<OfflineException>()),
      );

      // Reset clears client_id while keeping persistent host ID.
      await auth.disconnect();
      await auth.clearSavedClientId();
      expect(await auth.getOrCreateHostId(), firstHostId);
      final SiwcPendingAuth reRegistered = await auth.prepareAuthorization(
        redirectUri: 'http://127.0.0.1:43213/auth/callback',
        sendHostId: true,
      );
      expect(reRegistered.isDynamicRegistration, isTrue);
      expect(reRegistered.extAgentHostId, firstHostId);

      final AiExtractionResult offlineFallback = await gateway.extractHistory(
        clinicId: 'c-1',
        accessToken: '',
        sessionId: 's-1',
        language: AiLanguage.en,
        protocolTitle: 'BK Prosthetic',
        transcript: 'PATIENT: Medial socket pressure.',
      );
      expect(offlineFallback.isPendingCloudProcessing, isTrue);
      expect(offlineFallback.providerMode, 'offline_pending');
      expect(offlineFallback.draft.chiefComplaint, isEmpty);
    },
  );

  test(
    'real HttpServer + ResilientHttpClient verifies wire bytes and zero-secret diagnostics on invalid_grant',
    () async {
      final HttpServer server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      String? capturedMethod;
      String? capturedContentType;
      String? capturedAccept;
      Map<String, String> capturedForm = <String, String>{};
      int requestCount = 0;

      server.listen((HttpRequest req) async {
        requestCount++;
        capturedMethod = req.method;
        capturedContentType = req.headers.value(HttpHeaders.contentTypeHeader);
        capturedAccept = req.headers.value(HttpHeaders.acceptHeader);
        final String rawBody = await utf8.decodeStream(req);
        capturedForm = Uri.splitQueryString(rawBody);
        req.response
          ..statusCode = HttpStatus.badRequest
          ..headers.contentType = ContentType.json
          ..headers.set('x-request-id', 'req-wire-99')
          ..write(jsonEncode(<String, Object?>{'error': 'invalid_grant'}));
        await req.response.close();
      });

      try {
        final SiwcAuthService auth = SiwcAuthService(
          storage: _MemStorage(),
          dio: ResilientHttpClient.createDio(),
        );
        final SiwcPendingAuth pending = await auth.prepareAuthorization(
          redirectUri: 'http://127.0.0.1:43222/auth/callback',
        );
        const String secretCode = 'SENSITIVE_ONE_TIME_CODE_987654';
        int fgWaitCalls = 0;

        Object? thrown;
        try {
          await auth.completeAuthorization(
            pending: pending,
            code: secretCode,
            returnedState: pending.state,
            returnedClientId: 'oaiapp_wiretest123',
            callbackReceivedAt: DateTime.now().toUtc().subtract(
              const Duration(milliseconds: 12),
            ),
            callbackQueryKeys: const <String>[
              'code',
              'scope',
              'state',
              'client_id',
            ],
            callbackScope: 'openid profile email chatgpt.tokens.use.direct',
            tokenEndpointOverride:
                'http://127.0.0.1:${server.port}/oauth/token',
            waitForForegroundOnPreConnectError: () async {
              fgWaitCalls++;
            },
          );
        } catch (e) {
          thrown = e;
        }

        // Exact wire assertions against real TCP socket + ResilientHttpClient.
        expect(requestCount, 1);
        expect(fgWaitCalls, 0);
        expect(capturedMethod, 'POST');
        expect(
          capturedContentType?.toLowerCase(),
          startsWith('application/x-www-form-urlencoded'),
        );
        expect(capturedAccept, 'application/json');
        expect(capturedForm['grant_type'], 'authorization_code');
        expect(capturedForm['client_id'], 'oaiapp_wiretest123');
        expect(capturedForm['code'], secretCode);
        expect(
          capturedForm['redirect_uri'],
          'http://127.0.0.1:43222/auth/callback',
        );
        expect(capturedForm['code_verifier'], pending.codeVerifier);
        expect(capturedForm['resource'], 'https://api.openai.com/v1');

        // Zero-secret diagnostic checks.
        expect(thrown, isA<AuthException>());
        final String msg = (thrown! as AuthException).message;
        expect(msg, contains('invalid_grant'));
        expect(msg, contains('[http: 400]'));
        expect(msg, contains('[request-id: req-wire-99]'));
        expect(msg, contains('mode=dynamic'));
        expect(msg, contains('cb_client=oaiapp_wir...len=18'));
        expect(msg, contains('cb_keys=[code,scope,state,client_id]'));
        expect(msg, contains('code_len=${secretCode.length}'));
        expect(msg, contains('delay_ms='));
        expect(msg, contains('fg_retry=false'));
        expect(msg, contains('port=43222'));
        expect(msg.contains(secretCode), isFalse);
        expect(msg.contains(pending.codeVerifier), isFalse);
        expect(msg.contains(pending.state), isFalse);
      } finally {
        await server.close(force: true);
      }
    },
  );

  test(
    'retries exactly once after waiting for foreground on pre-connect socket error only',
    () async {
      final _MemStorage storage = _MemStorage();
      int attempts = 0;
      int fgWaitCalls = 0;
      late SiwcPendingAuth pending;

      final Dio dio = Dio();
      dio.httpClientAdapter = _MockAdapter((RequestOptions opts) {
        attempts++;
        if (attempts == 1) {
          throw DioException.connectionError(
            requestOptions: opts,
            reason: 'Failed host lookup (backgrounded)',
            error: const SocketException('Failed host lookup'),
          );
        }
        return ResponseBody.fromString(
          jsonEncode(<String, Object?>{
            'access_token': 'fg-access-token',
            'refresh_token': 'fg-refresh-token',
            'id_token': _fakeJwt(<String, Object?>{
              'sub': 'chatgpt-fg-1',
              'email': 'fg@chatgpt.example',
              'nonce': pending.nonce,
            }),
            'expires_in': 3600,
            'scope':
                'openid profile email offline_access resource.invoke chatgpt.tokens.use.direct',
          }),
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>['application/json'],
          },
        );
      });

      final SiwcAuthService auth = SiwcAuthService(storage: storage, dio: dio);
      pending = await auth.prepareAuthorization(
        redirectUri: 'http://127.0.0.1:43223/auth/callback',
      );
      final SiwcSession session = await auth.completeAuthorization(
        pending: pending,
        code: 'code-fg-ok',
        returnedState: pending.state,
        returnedClientId: 'oaiapp_fg1234',
        waitForForegroundOnPreConnectError: () async {
          fgWaitCalls++;
        },
      );
      expect(attempts, 2);
      expect(fgWaitCalls, 1);
      expect(session.accessToken, 'fg-access-token');
    },
  );
}
