import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:po_clinical_studio/app/app.dart';
import 'package:po_clinical_studio/core/services/connectivity_service.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/database/database_provider.dart';
import 'package:po_clinical_studio/features/cases/data/case_repository.dart';
import 'package:po_clinical_studio/features/cases/domain/case_form_data.dart';
import 'package:po_clinical_studio/features/patients/data/patient_repository.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
    await db.anatomyDao.ensureStandardLandmarksSeeded();
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'opens 3D Anatomy Studio, places custom landmark, and saves plane',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final Patient patient = await DriftPatientRepository(
        db.patientsDao,
      ).createPatient(const PatientFormData(fullName: 'Vikram 3D Flow'));
      final Case c = await DriftCaseRepository(db.casesDao).createCase(
        CaseFormData(
          patientId: patient.id,
          domain: 'prosthetics',
          anatomicalRegion: 'lower_limb',
          laterality: 'right',
        ),
      );

      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(db),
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
        await tester.tap(find.text('3D Anatomy'));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining(
            'manual physical measurement remains authoritative',
          ),
          findsOneWidget,
        );

        await tester.tap(find.text('Posterior'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Circumferential plane'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Save plane annotation'));
        await tester.tap(find.text('Save plane annotation'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Place custom landmark'));
        await tester.tap(find.text('Place custom landmark'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('anatomy_3d_canvas')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Landmark code'),
          'TEST_LM',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Landmark label'),
          'Synthetic bony point',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Place landmark'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pumpAndSettle();

        final lms = await db.anatomyDao.getLandmarksForModel('lower_limb');
        expect(lms.any((l) => l.code == 'TEST_LM'), isTrue);

        final anns =
            await (db.select(db.anatomicalAnnotations)
              ..where((t) => t.caseId.equals(c.id))).get();
        expect(anns.any((a) => a.annotationType == 'plane'), isTrue);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );
}
