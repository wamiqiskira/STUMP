import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:po_clinical_studio/app/app.dart';
import 'package:po_clinical_studio/core/services/connectivity_service.dart';
import 'package:po_clinical_studio/core/services/secure_storage_service.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/database/database_provider.dart';
import 'package:po_clinical_studio/features/authentication/presentation/auth_providers.dart';
import 'package:po_clinical_studio/features/cases/domain/case_form_data.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';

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

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
    await db.measurementsDao.ensureStarterTemplatesSeeded();
    final p = await db.patientsDao.createPatientAtomic(
      const PatientFormData(
        fullName: 'Sunita Devi Phone Viewport Check',
        mobileNumber: '9876543210',
      ),
    );
    await db.casesDao.createCaseAtomic(
      CaseFormData(
        patientId: p.id,
        domain: 'prosthetics',
        anatomicalRegion: 'lower_limb',
        deviceId: 'dev-pros-ll-bk',
        deviceNameSnapshot: 'Transtibial / Below knee (BK)',
        laterality: 'right',
        diagnosis: 'Traumatic transtibial amputation long label check',
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'Notes-style Home and Unified Anatomical Sheet render cleanly on 390x844 phone with zero overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(db),
              secureStorageServiceProvider.overrideWithValue(_MemStorage()),
              connectivityStatusProvider.overrideWith(
                (ref) => Stream<ConnectivityStatus>.value(
                  ConnectivityStatus.offline,
                ),
              ),
            ],
            child: const PoClinicalStudioApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Confirm Notes-style card renders on phone viewport with no overflow.
        expect(find.text('Sunita Devi Phone Viewport Check'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Open existing unified record sheet on phone.
        await tester.tap(find.text('Sunita Devi Phone Viewport Check'));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        final Finder circCanvas = find.byKey(
          const ValueKey<String>('anatomical_circ_canvas'),
        );
        final Finder longCanvas = find.byKey(
          const ValueKey<String>('anatomical_long_canvas'),
        );
        expect(circCanvas, findsOneWidget);
        expect(longCanvas, findsOneWidget);
        // Guard against the collapsed-width bug on narrow phone screens.
        expect(tester.getSize(circCanvas).width, greaterThanOrEqualTo(260));
        expect(tester.getSize(longCanvas).width, greaterThanOrEqualTo(260));
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );
}
