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
import 'package:po_clinical_studio/features/cases/data/case_repository.dart';
import 'package:po_clinical_studio/features/cases/domain/case_form_data.dart';
import 'package:po_clinical_studio/features/patients/data/patient_repository.dart';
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
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'runs offline AI interview flow with SIWC card, saves pending transcript, and enforces review gate',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final Patient p = await DriftPatientRepository(
        db.patientsDao,
      ).createPatient(
        const PatientFormData(
          fullName: 'Meera Synthetic AI',
          aiProcessingConsent: false,
        ),
      );
      final Case c = await DriftCaseRepository(db.casesDao).createCase(
        CaseFormData(
          patientId: p.id,
          domain: 'orthotics',
          anatomicalRegion: 'lower_limb',
          laterality: 'left',
        ),
      );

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

        await tester.tap(find.text('Cases').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(c.jobNumber).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('AI Interview'));
        await tester.pumpAndSettle();

        // SIWC BYO ChatGPT card & separate AI consent warning shown
        expect(find.text('Bring Your Own ChatGPT (SIWC)'), findsOneWidget);
        expect(find.text('Continue with ChatGPT'), findsOneWidget);
        expect(
          find.textContaining('AI processing consent is NOT recorded'),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Start AI Interview'));
        await tester.tap(find.text('Start AI Interview'));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final Finder input = find.widgetWithText(
          TextField,
          'Enter transcript segment / clinician dictation',
        );
        await tester.ensureVisible(input);
        await tester.enterText(
          input,
          'Patient reports ankle drop since 6 months.',
        );
        await tester.ensureVisible(find.text('Add as patient'));
        await tester.tap(find.text('Add as patient'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(
          find.text('Patient reports ankle drop since 6 months.'),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Stop & extract draft'));
        await tester.tap(find.text('Stop & extract draft'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('AI-GENERATED — PENDING CLINICIAN REVIEW'),
          findsOneWidget,
        );

        final historiesBefore = await db.select(db.clinicalHistories).get();
        expect(historiesBefore, isEmpty);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );
}
