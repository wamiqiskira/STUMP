import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:po_clinical_studio/app/app.dart';
import 'package:po_clinical_studio/core/services/connectivity_service.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/database/database_provider.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.patientsDao.ensureDefaultWorkspace();
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'registers patient offline, views 9-tab profile, edits with audit trail, and reflects live Dashboard count',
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
        // Start on Notes-style Home -> Register patient.
        final Finder registerBtn = find.text('Register patient').first;
        await tester.ensureVisible(registerBtn);
        await tester.pumpAndSettle();
        await tester.tap(registerBtn);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();

        expect(find.text('Identification'), findsOneWidget);

        // Fill patient fields (name, mobile, allergies) and toggle consents.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Full name *'),
          'Kiran Synthetic',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Mobile number'),
          '9876543210',
        );
        await tester.enterText(
          find.widgetWithText(
            TextFormField,
            'Allergies & material sensitivities',
          ),
          'Latex',
        );

        final Finder dataConsentSwitch = find.widgetWithText(
          SwitchListTile,
          'Data processing consent',
        );
        await tester.ensureVisible(dataConsentSwitch);
        await tester.tap(dataConsentSwitch);
        await tester.pumpAndSettle();

        final Finder saveButton = find.widgetWithText(
          FilledButton,
          'Save patient',
        );
        await tester.tap(saveButton);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pumpAndSettle();

        // Verify landed on Patient Profile with generated ID & allergies banner.
        expect(find.text('Kiran Synthetic'), findsWidgets);
        expect(find.textContaining('PO-'), findsWidgets);
        expect(find.textContaining('Latex'), findsWidgets);
        expect(find.text('Overview'), findsOneWidget);
        expect(find.text('Activity Log'), findsOneWidget);

        // Dismiss the creation SnackBar so it does not cover the Save button.
        ScaffoldMessenger.of(
          tester.element(find.byType(Scaffold).last),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        // Edit patient occupation and save.
        await tester.tap(find.byTooltip('Edit patient'));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Occupation'),
          'Physiotherapist',
        );
        final Finder saveChangesButton = find.widgetWithText(
          FilledButton,
          'Save changes',
        );
        await tester.tap(saveChangesButton);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Physiotherapist'), findsOneWidget);

        // Scroll horizontal TabBar to the Activity Log tab and verify both entries.
        await tester.drag(find.byType(TabBar), const Offset(-1000, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Activity Log'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Registered patient Kiran Synthetic'),
          findsOneWidget,
        );
        expect(find.textContaining('Updated occupation'), findsOneWidget);

        // Return to Dashboard and verify live patient count = 1,
        // and verify patient appears in Patients directory.
        await tester.tap(find.text('Dashboard'));
        await tester.pumpAndSettle();
        expect(find.text('1'), findsWidgets);
        await tester.tap(find.text('Patients').first);
        await tester.pumpAndSettle();
        expect(find.text('Kiran Synthetic'), findsOneWidget);
      } finally {
        // Unmount tree and flush Drift's Duration.zero stream cleanup timers.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );
}
