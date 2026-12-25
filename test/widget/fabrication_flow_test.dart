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
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('records casting, design revision, and fitting offline', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final Patient p = await DriftPatientRepository(
      db.patientsDao,
    ).createPatient(const PatientFormData(fullName: 'Kiran Fab Flow'));
    final Case c = await DriftCaseRepository(db.casesDao).createCase(
      CaseFormData(
        patientId: p.id,
        domain: 'prosthetics',
        anatomicalRegion: 'lower_limb',
        laterality: 'left',
      ),
    );

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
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

      await tester.tap(find.text('Cases').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(c.jobNumber).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fabrication & fitting'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Casting method'),
        'Fiberglass wrap',
      );
      await tester.tap(find.text('Save casting'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Fiberglass wrap'), findsOneWidget);

      await tester.tap(find.text('Design'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Socket / orthosis design'),
        'TSB socket design',
      );
      await tester.tap(find.text('Save design revision'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();
      expect(find.text('v1'), findsOneWidget);
      expect(find.text('TSB socket design'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 20));
    }
  });
}
