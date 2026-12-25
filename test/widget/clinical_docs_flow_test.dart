import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:po_clinical_studio/app/app.dart';
import 'package:po_clinical_studio/core/services/connectivity_service.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/database/database_provider.dart';
import 'package:po_clinical_studio/features/cases/domain/case_form_data.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
    await db.measurementsDao.ensureStarterTemplatesSeeded();
    final patient = await db.patientsDao.createPatientAtomic(
      const PatientFormData(fullName: 'Rohan Synthetic'),
    );
    await db.casesDao.createCaseAtomic(
      CaseFormData(
        patientId: patient.id,
        domain: 'prosthetics',
        anatomicalRegion: 'lower_limb',
        deviceId: 'dev-pros-ll-bk',
        laterality: 'right',
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'saves prosthetic assessment, revisioned note, and visit offline',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1120, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            connectivityStatusProvider.overrideWith(
              (ref) =>
                  Stream<ConnectivityStatus>.value(ConnectivityStatus.offline),
            ),
          ],
          child: const PoClinicalStudioApp(),
        ),
      );
      await tester.pumpAndSettle();

      try {
        await tester.tap(find.text('Cases'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rohan Synthetic'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Clinical docs'));
        await tester.pumpAndSettle();

        // Examination tab: defaults to Prosthetic for prosthetic case.
        await tester.tap(find.text('Examination'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Residual limb length'),
          '18.5 cm',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Save assessment'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pumpAndSettle();
        await tester.drag(
          find.byType(SingleChildScrollView).last,
          const Offset(0, -1500),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('PROSTHETIC (draft)'), findsOneWidget);

        // Notes tab: add & edit note, verify revision trail.
        await tester.tap(find.text('Notes'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Add note'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Clinical note'),
          'Original clinical observation.',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Save note'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Original clinical observation.'), findsOneWidget);

        await tester.tap(find.byTooltip('Edit note'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Clinical note'),
          'Revised clinical observation.',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Save note'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Revised clinical observation.'), findsOneWidget);

        // Visits tab: log visit.
        await tester.tap(find.text('Visits'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Log visit'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Visit summary'),
          'Completed initial prosthetic check.',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Save visit'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Completed initial prosthetic check.'),
          findsOneWidget,
        );
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );
}
