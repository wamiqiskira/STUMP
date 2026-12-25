import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/app/environment.dart';
import 'package:po_clinical_studio/core/constants/clinical_constants.dart';
import 'package:po_clinical_studio/core/errors/app_exception.dart';
import 'package:po_clinical_studio/core/services/secure_storage_service.dart';
import 'package:po_clinical_studio/features/authentication/data/auth_repository.dart';
import 'package:po_clinical_studio/features/authentication/domain/auth_models.dart';

class _InMemorySecureStorage extends SecureStorageService {
  final Map<String, String> store = <String, String>{};

  @override
  Future<void> write({required String key, required String value}) async {
    store[key] = value;
  }

  @override
  Future<String?> read({required String key}) async => store[key];

  @override
  Future<void> delete({required String key}) async {
    store.remove(key);
  }
}

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return _handler(options);
  }
}

void main() {
  test(
    'LocalOfflineAuthRepository restores local session and switches roles',
    () async {
      final _InMemorySecureStorage storage = _InMemorySecureStorage();
      final LocalOfflineAuthRepository repo = LocalOfflineAuthRepository(
        storage,
      );

      final AuthSession? initial = await repo.restoreSession();
      expect(initial, isNotNull);
      expect(initial!.isOfflineLocalMode, isTrue);
      expect(initial.canApproveClinicalRecords, isTrue);

      final AuthSession student = await repo.switchLocalRole(UserRole.student);
      expect(student.role, UserRole.student);
      expect(student.canApproveClinicalRecords, isFalse);
      expect(student.canWriteClinicalRecords, isTrue);

      final AuthSession ro = await repo.switchLocalRole(UserRole.readOnly);
      expect(ro.canWriteClinicalRecords, isFalse);

      await expectLater(
        () => repo.signIn(email: 'a@b.com', password: 'pw'),
        throwsA(isA<OfflineException>()),
      );

      await repo.signOut();
      expect(storage.store, isEmpty);
    },
  );

  test(
    'SupabaseAuthRepository signs in, persists encrypted session, refreshes, and revokes',
    () async {
      final _InMemorySecureStorage storage = _InMemorySecureStorage();
      int callCount = 0;
      final Dio dio = Dio(BaseOptions(baseUrl: 'https://example.supabase.co'));
      dio.httpClientAdapter = _FakeHttpAdapter((RequestOptions opts) {
        callCount++;
        if (opts.path == '/auth/v1/token') {
          final String grant =
              opts.queryParameters['grant_type']?.toString() ?? '';
          return ResponseBody.fromString(
            jsonEncode(<String, Object?>{
              'access_token':
                  grant == 'refresh_token' ? 'refreshed-jwt' : 'initial-jwt',
              'refresh_token': 'refresh-123',
              'expires_in': 3600,
              'user': <String, Object?>{
                'id': 'u-123',
                'email': 'clinician@example.org',
                'user_metadata': <String, Object?>{'full_name': 'Dr. Meera'},
                'app_metadata': <String, Object?>{
                  'role': 'orthotist',
                  'clinic_id': 'c-99',
                  'clinic_name': 'Rehab Demo Clinic',
                },
              },
            }),
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        return ResponseBody.fromString('', 204);
      });

      final SupabaseAuthRepository repo = SupabaseAuthRepository(
        environment: const EnvironmentConfig(
          environment: AppEnvironment.prod,
          supabaseUrl: 'https://example.supabase.co',
          supabaseAnonKey: 'anon-public-key',
        ),
        storage: storage,
        dio: dio,
      );

      final AuthSession session = await repo.signIn(
        email: 'clinician@example.org',
        password: 'secret',
      );
      expect(session.accessToken, 'initial-jwt');
      expect(session.role, UserRole.orthotist);
      expect(session.clinicId, 'c-99');

      final AuthSession? restored = await repo.restoreSession();
      expect(restored?.fullName, 'Dr. Meera');

      final AuthSession? refreshed = await repo.refreshSession(session);
      expect(refreshed?.accessToken, 'refreshed-jwt');

      await repo.signOut();
      expect(storage.store, isEmpty);
      expect(callCount, greaterThanOrEqualTo(3));
    },
  );
}
