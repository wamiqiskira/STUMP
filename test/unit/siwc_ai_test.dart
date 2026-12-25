import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/core/errors/app_exception.dart';
import 'package:po_clinical_studio/core/services/secure_storage_service.dart';
import 'package:po_clinical_studio/features/ai_assistant/data/ai_gateway_service.dart';
import 'package:po_clinical_studio/features/ai_assistant/data/siwc_ai_gateway_service.dart';
import 'package:po_clinical_studio/features/ai_assistant/data/siwc_auth_service.dart';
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
    'PKCE S256 matches RFC 7636 vector and builds official SIWC authorize URL',
    () {
      const String rfcVerifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
      const String expectedChallenge =
          'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';
      expect(
        SiwcAuthService.deriveCodeChallenge(rfcVerifier),
        expectedChallenge,
      );

      final SiwcAuthService auth = SiwcAuthService(storage: _MemStorage());
      final SiwcPendingAuth pending = auth.beginAuthorization(
        clientId: 'oaiapp_test123',
        redirectUri: 'org.poclinicalstudio.app://oauth/siwc-callback',
      );
      expect(
        pending.authorizationUri.toString(),
        startsWith('https://auth.openai.com/api/accounts/authorize?'),
      );
      expect(
        pending.authorizationUri.queryParameters['code_challenge_method'],
        'S256',
      );
      expect(
        pending.authorizationUri.queryParameters['scope'],
        contains('chatgpt.tokens.use.direct'),
      );
      expect(
        pending.authorizationUri.queryParameters['client_id'],
        'oaiapp_test123',
      );
    },
  );

  test('rejects OAuth callback on state mismatch (CSRF protection)', () async {
    final SiwcAuthService auth = SiwcAuthService(storage: _MemStorage());
    final SiwcPendingAuth pending = auth.beginAuthorization(
      clientId: 'oaiapp_test123',
      redirectUri: 'org.poclinicalstudio.app://oauth/siwc-callback',
    );
    await expectLater(
      () => auth.completeAuthorization(
        pending: pending,
        code: 'auth-code-1',
        returnedState: 'wrong-state',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test(
    'completes PKCE code exchange, rotates refresh token, calls /v1/responses, and disconnects',
    () async {
      final _MemStorage storage = _MemStorage();
      int tokenCalls = 0;
      int responseCalls = 0;
      String? lastAuthHeader;
      late SiwcPendingAuth pendingRef;

      final Dio authDio = Dio();
      authDio.httpClientAdapter = _MockAdapter((RequestOptions opts) {
        tokenCalls++;
        final bool isRefresh = opts.data.toString().contains('refresh_token');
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
      pendingRef = auth.beginAuthorization(
        clientId: 'oaiapp_demo',
        redirectUri: 'org.poclinicalstudio.app://oauth/siwc-callback',
      );

      final SiwcSession session = await auth.completeAuthorization(
        pending: pendingRef,
        code: 'code-123',
        returnedState: pendingRef.state,
      );
      expect(session.email, 'clinician@chatgpt.example');
      expect(session.hasTokenSharingScope, isTrue);

      final SiwcSession? rotated = await auth.refreshSession(session);
      expect(rotated?.accessToken, 'siwc-access-v2');
      expect(rotated?.refreshToken, 'siwc-refresh-v2');
      expect(tokenCalls, 2);

      final Dio apiDio = Dio(BaseOptions(baseUrl: 'https://api.openai.com'));
      apiDio.httpClientAdapter = _MockAdapter((RequestOptions opts) {
        responseCalls++;
        lastAuthHeader = opts.headers['Authorization']?.toString();
        return ResponseBody.fromString(
          jsonEncode(<String, Object?>{
            'output': <Object?>[
              <String, Object?>{
                'content': <Object?>[
                  <String, Object?>{
                    'text': jsonEncode(<String, Object?>{
                      'chief_complaint': 'Medial socket pressure',
                      'unanswered_questions': <String>['Exact wear hours/day'],
                      'contradictions': <String>[],
                    }),
                  },
                ],
              },
            ],
          }),
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>['application/json'],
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
      expect(responseCalls, 1);
      expect(lastAuthHeader, 'Bearer siwc-access-v2');
      expect(result.providerMode, 'chatgpt_siwc');
      expect(result.creditsCharged, 0);
      expect(result.draft.chiefComplaint, 'Medial socket pressure');
      expect(result.draft.surgicalHistory, isEmpty);

      await auth.disconnect();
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
