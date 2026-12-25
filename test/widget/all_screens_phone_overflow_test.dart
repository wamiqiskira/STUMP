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
        fullName: 'Vikram Audit Phone',
        mobileNumber: '9988776655',
        allergies: 'Neoprene',
      ),
    );
    await db.casesDao.createCaseAtomic(
      CaseFormData(
        patientId: p.id,
        domain: 'orthotics',
        anatomicalRegion: 'lower_limb',
        deviceId: 'dev-orth-fa-solid-afo',
        deviceNameSnapshot: 'Solid AFO',
        laterality: 'bilateral',
        diagnosis: 'Bilateral foot drop spastic diplegia',
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'all primary navigation tabs render cleanly on 390x844 phone with zero overflow',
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

        for (final String tab in const <String>[
          'Dashboard',
          'Patients',
          'Cases',
          'Templates',
          'Settings',
        ]) {
          await tester.tap(find.text(tab).last);
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or error detected on $tab tab at 390x844',
          );
        }
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );
}
