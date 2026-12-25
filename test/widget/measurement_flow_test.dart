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
  late String caseId;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
    await db.measurementsDao.ensureStarterTemplatesSeeded();
    final patient = await db.patientsDao.createPatientAtomic(
      const PatientFormData(fullName: 'Dev Synthetic'),
    );
    final c = await db.casesDao.createCaseAtomic(
      CaseFormData(
        patientId: patient.id,
        domain: 'orthotics',
        anatomicalRegion: 'lower_limb',
        deviceId: 'dev-orth-fa-solid-afo',
        laterality: 'bilateral',
      ),
    );
    caseId = c.id;
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'completes guided bilateral AFO measurement entry and displays DRAFT templates',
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
        // Cases -> CaseDetail -> Measurements.
        await tester.tap(find.text('Cases'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dev Synthetic'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Measurements'));
        await tester.pumpAndSettle();

        expect(find.text('Measurement setup'), findsOneWidget);
        expect(find.textContaining('DRAFT template'), findsOneWidget);

        // Start guided entry (Right session).
        await tester.tap(
          find.widgetWithText(FilledButton, 'Start guided measurements'),
        );
        await tester.pumpAndSettle();

        expect(find.text('Field 1 of 5 • Required'), findsOneWidget);
        await tester.enterText(find.byType(TextFormField).first, '24.5');
        await tester.pumpAndSettle();
        expect(find.text('Stored canonically: 245 mm'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, 'Save & next'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();

        // Jump to Summary and verify bilateral comparison table renders.
        await tester.tap(find.text('Summary'));
        await tester.pumpAndSettle();
        expect(find.text('Bilateral comparison'), findsOneWidget);
        expect(find.text('24.5 cm'), findsWidgets);

        // Visit Templates tab and verify DRAFT templates list.
        await tester.tap(find.text('Templates'));
        await tester.pumpAndSettle();
        expect(find.text('25'), findsOneWidget);
        expect(find.textContaining('BK prosthesis'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(caseId, isNotEmpty);
    },
  );
}
