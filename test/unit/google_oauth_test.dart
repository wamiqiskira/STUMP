import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/app/environment.dart';
import 'package:po_clinical_studio/core/errors/app_exception.dart';
import 'package:po_clinical_studio/core/services/oauth_loopback_server.dart';
import 'package:po_clinical_studio/core/services/secure_storage_service.dart';
import 'package:po_clinical_studio/features/authentication/data/auth_repository.dart';
import 'package:po_clinical_studio/features/authentication/domain/auth_models.dart';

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

void main() {
  const EnvironmentConfig cloudEnv = EnvironmentConfig(
    environment: AppEnvironment.prod,
    supabaseUrl: 'https://rpvyuwanaoicvgfwywlo.supabase.co',
    supabaseAnonKey: 'sb_publishable_test_only',
  );

  test(
    'PKCE challenge matches RFC 7636 vector and builds Supabase Google authorize URL',
    () {
      const String rfcVerifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
      const String expectedChallenge =
          'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';
      expect(
        AuthRepository.derivePkceChallenge(rfcVerifier),
        expectedChallenge,
      );

      final SupabaseAuthRepository repo = SupabaseAuthRepository(
        environment: cloudEnv,
        storage: _MemStorage(),
      );
      final SupabaseOAuthPending pending = repo.beginGoogleOAuth(
        redirectUri: 'http://127.0.0.1:43220/auth/callback',
      );
      expect(
        pending.authorizeUri.toString(),
        startsWith(
          'https://rpvyuwanaoicvgfwywlo.supabase.co/auth/v1/authorize?',
        ),
      );
      final Map<String, String> q = pending.authorizeUri.queryParameters;
      expect(q['provider'], 'google');
      expect(q['redirect_to'], 'http://127.0.0.1:43220/auth/callback');
      expect(q['code_challenge'], pending.codeChallenge);
      expect(q['code_challenge_method'], 's256');
      expect(q['access_type'], 'offline');
      expect(q['prompt'], 'select_account');
    },
  );

  test(
    'OAuthLoopbackServer binds 127.0.0.1, catches Google PKCE code, ignores favicon, and closes',
    () async {
      final OAuthLoopbackServer server = await OAuthLoopbackServer.start(
        pageTitle: 'P&O Clinical Studio — Sign in with Google',
        successHeading: 'Signed in with Google',
      );
      expect(
        server.redirectUri,
        matches(RegExp(r'^http://127\.0\.0\.1:\d+/auth/callback$')),
      );

      final Future<OAuthCallbackResult> cbFuture = server.waitForCallback();
      final HttpClient client = HttpClient();
      try {
        final HttpClientRequest faviconReq = await client.getUrl(
          Uri.parse('http://127.0.0.1:${server.port}/favicon.ico'),
        );
        final HttpClientResponse faviconRes = await faviconReq.close();
        expect(faviconRes.statusCode, HttpStatus.notFound);
        await faviconRes.drain<void>();

        final HttpClientRequest req = await client.getUrl(
          Uri.parse('${server.redirectUri}?code=sb-pkce-code-1'),
        );
        final HttpClientResponse res = await req.close();
        expect(res.statusCode, HttpStatus.ok);
        final String html = await utf8.decodeStream(res);
        expect(html, contains('Signed in with Google'));

        final OAuthCallbackResult cb = await cbFuture;
        expect(cb.code, 'sb-pkce-code-1');
        expect(cb.hasError, isFalse);
        expect(server.isClosed, isTrue);
      } finally {
        client.close(force: true);
        await server.close();
      }
    },
  );

  test(
    'completeGoogleOAuth exchanges PKCE code, enriches clinic membership, and persists session',
    () async {
      final _MemStorage storage = _MemStorage();
      String? tokenPath;
      String? tokenGrantType;
      Map<String, Object?>? tokenBody;
      bool queriedMembership = false;

      final Dio dio = Dio(BaseOptions(baseUrl: cloudEnv.supabaseUrl));
      dio.httpClientAdapter = _MockAdapter((RequestOptions opts) {
        if (opts.path == '/auth/v1/token') {
          tokenPath = opts.path;
          tokenGrantType = opts.queryParameters['grant_type']?.toString();
          tokenBody = Map<String, Object?>.from(
            opts.data as Map<String, Object?>,
          );
          return ResponseBody.fromString(
            jsonEncode(<String, Object?>{
              'access_token': 'sb-access-google-1',
              'refresh_token': 'sb-refresh-google-1',
              'expires_in': 3600,
              'user': <String, Object?>{
                'id': 'user-google-1',
                'email': 'dr.asha@example.com',
                'user_metadata': <String, Object?>{'name': 'Dr. Asha Rao'},
                'app_metadata': <String, Object?>{},
              },
            }),
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        if (opts.path == '/rest/v1/clinic_members') {
          queriedMembership = true;
          return ResponseBody.fromString(
            jsonEncode(<Object?>[
              <String, Object?>{
                'clinic_id': 'clinic-uuid-123',
                'role': 'clinic_admin',
                'clinics': <String, Object?>{'name': "Dr. Asha Rao's Clinic"},
              },
            ]),
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        return ResponseBody.fromString('{}', 404);
      });

      final SupabaseAuthRepository repo = SupabaseAuthRepository(
        environment: cloudEnv,
        storage: storage,
        dio: dio,
      );
      final SupabaseOAuthPending pending = repo.beginGoogleOAuth(
        redirectUri: 'http://127.0.0.1:43221/auth/callback',
      );
      final AuthSession session = await repo.completeGoogleOAuth(
        pending: pending,
        authCode: 'sb-pkce-code-1',
      );

      expect(tokenPath, '/auth/v1/token');
      expect(tokenGrantType, 'pkce');
      expect(tokenBody?['auth_code'], 'sb-pkce-code-1');
      expect(tokenBody?['code_verifier'], pending.codeVerifier);
      expect(queriedMembership, isTrue);
      expect(session.fullName, 'Dr. Asha Rao');
      expect(session.email, 'dr.asha@example.com');
      expect(session.clinicId, 'clinic-uuid-123');
      expect(session.clinicName, "Dr. Asha Rao's Clinic");
      expect(session.isAdmin, isTrue);

      final AuthSession? restored = await repo.restoreSession();
      expect(restored?.accessToken, 'sb-access-google-1');
      expect(restored?.clinicId, 'clinic-uuid-123');
    },
  );

  test('parseOAuthCallbackInput extracts code or error cleanly', () {
    final ok = AuthRepository.parseOAuthCallbackInput(
      'http://127.0.0.1:45123/auth/callback?code=abc123',
    );
    expect(ok.code, 'abc123');
    expect(ok.error, isNull);

    final err = AuthRepository.parseOAuthCallbackInput(
      'http://127.0.0.1:45123/auth/callback?error=access_denied&error_description=User+cancelled',
    );
    expect(err.error, 'access_denied');
    expect(err.errorDescription, 'User cancelled');

    expect(
      () => LocalOfflineAuthRepository(
        _MemStorage(),
      ).beginGoogleOAuth(redirectUri: 'http://127.0.0.1:1/auth/callback'),
      throwsA(isA<OfflineException>()),
    );
  });

  test(
    'signInWithGoogleIdToken exchanges native id_token via grant_type=id_token and enriches clinic',
    () async {
      final _MemStorage storage = _MemStorage();
      String? tokenGrantType;
      Map<String, Object?>? tokenBody;

      final Dio dio = Dio(BaseOptions(baseUrl: cloudEnv.supabaseUrl));
      dio.httpClientAdapter = _MockAdapter((RequestOptions opts) {
        if (opts.path == '/auth/v1/token') {
          tokenGrantType = opts.queryParameters['grant_type']?.toString();
          tokenBody = Map<String, Object?>.from(
            opts.data as Map<String, Object?>,
          );
          return ResponseBody.fromString(
            jsonEncode(<String, Object?>{
              'access_token': 'sb-native-google-1',
              'refresh_token': 'sb-native-refresh-1',
              'expires_in': 3600,
              'user': <String, Object?>{
                'id': 'user-native-1',
                'email': 'dr.meera@example.com',
                'user_metadata': <String, Object?>{'name': 'Dr. Meera Nair'},
                'app_metadata': <String, Object?>{},
              },
            }),
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        if (opts.path == '/rest/v1/clinic_members') {
          return ResponseBody.fromString(
            jsonEncode(<Object?>[
              <String, Object?>{
                'clinic_id': 'clinic-native-99',
                'role': 'clinic_admin',
                'clinics': <String, Object?>{'name': "Dr. Meera Nair's Clinic"},
              },
            ]),
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        return ResponseBody.fromString('{}', 404);
      });

      final SupabaseAuthRepository repo = SupabaseAuthRepository(
        environment: cloudEnv,
        storage: storage,
        dio: dio,
      );
      final AuthSession session = await repo.signInWithGoogleIdToken(
        idToken: 'google-oidc-jwt-123',
        accessToken: 'google-at-456',
      );
      expect(tokenGrantType, 'id_token');
      expect(tokenBody?['provider'], 'google');
      expect(tokenBody?['id_token'], 'google-oidc-jwt-123');
      expect(tokenBody?['access_token'], 'google-at-456');
      expect(session.fullName, 'Dr. Meera Nair');
      expect(session.clinicId, 'clinic-native-99');
      expect((await repo.restoreSession())?.accessToken, 'sb-native-google-1');
    },
  );
}
