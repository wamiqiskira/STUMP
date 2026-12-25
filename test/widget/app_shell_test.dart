import 'package:drift/drift.dart' show Value;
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
    await db
        .into(db.clinics)
        .insert(
          ClinicsCompanion.insert(
            id: 'clinic-1',
            code: 'TEST-01',
            name: 'Synthetic Test Clinic',
          ),
        );
    await db
        .into(db.patients)
        .insert(
          PatientsCompanion.insert(
            id: 'pat-1',
            clinicId: 'clinic-1',
            patientNumber: 'PO-2026-000001',
            fullName: 'Asha Synthetic',
          ),
        );
    await db
        .into(db.cases)
        .insert(
          CasesCompanion.insert(
            id: 'case-1',
            clinicId: 'clinic-1',
            patientId: 'pat-1',
            jobNumber: 'PO-2026-000001-01',
            domain: 'orthotics',
            anatomicalRegion: 'lower_limb',
            laterality: 'left',
            status: const Value<String>('assessment'),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'phone viewport renders bottom NavigationBar, offline badge, and live counts',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 860);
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

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Offline'), findsWidgets);
      expect(find.text('Asha Synthetic'), findsOneWidget);
      expect(find.text('Total patients'), findsOneWidget);

      // Navigate to Settings and toggle Dark theme.
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      final MaterialApp app = tester.widget<MaterialApp>(
        find.byType(MaterialApp),
      );
      expect(app.themeMode, ThemeMode.dark);

      // Unmount tree so Riverpod cancels Drift stream subscriptions before tearDown.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets(
    'tablet viewport renders NavigationRail instead of NavigationBar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1120, 800);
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

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('P&O Clinical Studio'), findsWidgets);
      expect(find.text('Asha Synthetic'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );
}
