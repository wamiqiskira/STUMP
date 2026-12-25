import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:po_clinical_studio/app/app.dart';
import 'package:po_clinical_studio/app/environment.dart';
import 'package:po_clinical_studio/core/services/app_providers.dart';
import 'package:po_clinical_studio/core/services/connectivity_service.dart';
import 'package:po_clinical_studio/core/services/secure_storage_service.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/database/database_provider.dart';
import 'package:po_clinical_studio/features/authentication/presentation/auth_providers.dart';

class _MemStorage extends SecureStorageService {
  final Map<String, String> data = <String, String>{};

  @override
  Future<void> write({required String key, required String value}) async =>
      data[key] = value;

  @override
  Future<String?> read({required String key}) async => data[key];

  @override
  Future<void> delete({required String key}) async => data.remove(key);
}

void main() {
  late AppDatabase db;
  late _MemStorage storage;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    storage = _MemStorage();
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'shows first-open /welcome Google sign-in gate on 390x844 phone and enters dashboard on offline continue',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const EnvironmentConfig cloudEnv = EnvironmentConfig(
        environment: AppEnvironment.prod,
        supabaseUrl: 'https://rpvyuwanaoicvgfwywlo.supabase.co',
        supabaseAnonKey: 'sb_publishable_test_only',
      );

      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              environmentConfigProvider.overrideWithValue(cloudEnv),
              appDatabaseProvider.overrideWithValue(db),
              secureStorageServiceProvider.overrideWithValue(storage),
              connectivityStatusProvider.overrideWith(
                (ref) =>
                    Stream<ConnectivityStatus>.value(ConnectivityStatus.online),
              ),
            ],
            child: const PoClinicalStudioApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Continue with Google'), findsOneWidget);
        expect(find.text('Sign in'), findsOneWidget);
        expect(find.text('Continue offline without account'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(
          find.text('Continue offline without account'),
        );
        await tester.tap(find.text('Continue offline without account'));
        await tester.pumpAndSettle();

        expect(storage.data['po_clinical_offline_guest_v1'], 'true');
        expect(find.text('New record'), findsWidgets);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );
}
