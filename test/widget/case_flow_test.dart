import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:po_clinical_studio/app/app.dart';
import 'package:po_clinical_studio/core/constants/clinical_constants.dart';
import 'package:po_clinical_studio/core/services/connectivity_service.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/database/database_provider.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
    await db.patientsDao.createPatientAtomic(
      PatientFormData(
        fullName: 'Ananya Synthetic',
        registrationDate: DateTime(2026, 9, 1),
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'creates case offline, transitions status with history, and browses device library',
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
        // Navigate Cases -> Create case.
        await tester.tap(find.text('Cases').first);
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(FilledButton, 'Create case').first,
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();

        // Select seeded patient.
        await tester.tap(find.byType(DropdownButtonFormField<String?>).first);
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Ananya Synthetic').last);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();

        // Verify live job number preview renders.
        expect(find.textContaining('-01'), findsWidgets);

        // Enter diagnosis and save via docked Save case button.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Clinical diagnosis'),
          'Right transtibial amputation',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Save case'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pumpAndSettle();

        // Landed on CaseDetailScreen.
        expect(find.text('12-stage lifecycle progress'), findsOneWidget);
        expect(find.text('Right transtibial amputation'), findsOneWidget);

        // Update status -> Measurements pending.
        await tester.tap(find.widgetWithText(FilledButton, 'Update status'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<CaseStatus>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Measurements pending').last);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Save status'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining(
            'Status changed: Registered → Measurements pending',
          ),
          findsOneWidget,
        );

        // Navigate to Device library and verify seeded categories render.
        await tester.tap(find.byTooltip('Back to cases'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Device library'));
        await tester.pumpAndSettle();
        expect(find.text('Lower limb prosthetics'), findsOneWidget);
        expect(find.text('Foot and ankle'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );
}
