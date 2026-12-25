import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/core/errors/app_exception.dart';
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
      expect(pending.extAgentHostId, startsWith('urn:uuid:'));
      expect(
        pending.authorizationUri.toString(),
        startsWith('https://auth.openai.com/api/accounts/authorize?'),
      );
      final Map<String, String> q = pending.authorizationUri.queryParameters;
      expect(q['client_id'], 'dynamic_agent_client');
      expect(q['agent_name_hint'], 'P&O Clinical Studio');
      expect(q['ext_agent_host_id'], pending.extAgentHostId);
      expect(q['resource'], 'https://api.openai.com/v1');
      expect(q['redirect_uri'], 'http://127.0.0.1:43210/auth/callback');
      expect(q['code_challenge_method'], 'S256');
      expect(q['scope'], contains('chatgpt.tokens.use.direct'));
    },
  );

  test(
    'loopback server binds 127.0.0.1, captures callback params, ignores favicon, and closes',
    () async {
      final SiwcLoopbackServer server = await SiwcLoopbackServer.start();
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

        final HttpClientRequest req = await client.getUrl(
          Uri.parse(
            '${server.redirectUri}?code=code-123&state=st-abc&client_id=oaiapp_dyn999',
          ),
        );
        final HttpClientResponse res = await req.close();
        expect(res.statusCode, HttpStatus.ok);
        final String html = await utf8.decodeStream(res);
        expect(html, contains('ChatGPT connected'));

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
    'exchanges issued client_id, reuses it without agent_name_hint, refreshes, and calls streaming /v1/responses',
    () async {
      final _MemStorage storage = _MemStorage();
      final List<Map<String, Object?>> tokenBodies = <Map<String, Object?>>[];
      late SiwcPendingAuth pendingRef;

      final Dio authDio = Dio();
      authDio.httpClientAdapter = _MockAdapter((RequestOptions opts) {
        final Map<String, Object?> payload = Map<String, Object?>.from(
          opts.data as Map<String, Object?>,
        );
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
      );
      final String firstHostId = pendingRef.extAgentHostId;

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
      final String jsonDraft = jsonEncode(<String, Object?>{
        'chief_complaint': 'Medial socket pressure',
        'unanswered_questions': <String>['Exact wear hours/day'],
        'contradictions': <String>[],
      });
      final String sseBody = [
        'event: response.output_text.delta',
        'data: ${jsonEncode(<String, Object?>{'type': 'response.output_text.delta', 'delta': jsonDraft.substring(0, 20)})}',
        '',
        'event: response.output_text.delta',
        'data: ${jsonEncode(<String, Object?>{'type': 'response.output_text.delta', 'delta': jsonDraft.substring(20)})}',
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
}
