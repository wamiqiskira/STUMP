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
import 'package:po_clinical_studio/features/measurements/domain/anatomical_diagram_models.dart';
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
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'creates unified Patient+Case+Anatomical 1-inch measurements on ONE page and shows on Notes-style Home',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 960);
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

        // Tap New record on Notes-style Home Screen
        await tester.tap(find.text('New record').first);
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 180)),
        );
        await tester.pumpAndSettle();

        // Fill patient info + enter 1-inch circumferential & longitudinal values on the SAME page!
        await tester.enterText(
          find.widgetWithText(TextField, 'Patient full name *'),
          'Ramesh Anatomical Sheet',
        );

        final Finder circ0 = find.descendant(
          of: find.byKey(const ValueKey<String>('circ_pill_0')),
          matching: find.byType(TextField),
        );
        await tester.ensureVisible(circ0);
        await tester.enterText(circ0, '13.5');

        final Finder circ1 = find.descendant(
          of: find.byKey(const ValueKey<String>('circ_pill_1')),
          matching: find.byType(TextField),
        );
        await tester.enterText(circ1, '12.8');

        final Finder longSound = find.descendant(
          of: find.byKey(const ValueKey<String>('long_pill_0')),
          matching: find.byType(TextField),
        );
        await tester.ensureVisible(longSound);
        await tester.enterText(longSound, '34.0');

        // Save whole unified record in one tap
        await tester.tap(find.text('Save record'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 220)),
        );
        await tester.pumpAndSettle();

        // Verify patient + case + all 3 measurements persisted in SQLite losslessly
        final patients = await db.select(db.patients).get();
        expect(
          patients.any((p) => p.fullName == 'Ramesh Anatomical Sheet'),
          isTrue,
        );
        final cases = await db.select(db.cases).get();
        expect(cases.length, 1);
        final meas = await db.select(db.measurements).get();
        expect(meas.length, 3);

        // Return to Notes-style Home Screen and confirm record card appears immediately
        await tester.tap(find.byTooltip('Back to home'));
        await tester.pumpAndSettle();
        expect(find.text('Ramesh Anatomical Sheet'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );

  testWidgets(
    'preserves pre-existing patient and case fields when adding diagram measurements on unified sheet',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final Patient richPatient = await db.patientsDao.createPatientAtomic(
        const PatientFormData(
          fullName: 'Meera Data Preservation',
          mobileNumber: '9123456789',
          email: 'meera@clinic.example',
          address: '42 Rehab Lane, Pune',
          heightCm: 164.0,
          weightKg: 58.5,
          medicalHistory: 'Type 2 DM',
          dataProcessingConsent: true,
        ),
      );
      final Case richCase = await db.casesDao.createCaseAtomic(
        CaseFormData(
          patientId: richPatient.id,
          domain: 'prosthetics',
          anatomicalRegion: 'lower_limb',
          deviceId: 'dev-pros-ll-bk',
          deviceNameSnapshot: 'Transtibial / Below knee (BK)',
          designAttributes: const <String, String>{'socket_type': 'PTB'},
          laterality: 'right',
          diagnosis: 'Vascular transtibial amputation',
          referralInfo: 'Dr. Nair Ortho Dept',
          priority: 'urgent',
          notes: 'Preserve this fabrication note',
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

        await tester.tap(find.text('Meera Data Preservation'));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        final Finder circ0 = find.descendant(
          of: find.byKey(const ValueKey<String>('circ_pill_0')),
          matching: find.byType(TextField),
        );
        await tester.ensureVisible(circ0);
        await tester.enterText(circ0, '14.2');

        await tester.tap(find.text('Save record'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 240)),
        );
        await tester.pumpAndSettle();

        final Patient? reloadedPatient = await db.patientsDao.getPatientById(
          richPatient.id,
        );
        expect(reloadedPatient?.email, 'meera@clinic.example');
        expect(reloadedPatient?.address, '42 Rehab Lane, Pune');
        expect(reloadedPatient?.heightCm, 164.0);
        expect(reloadedPatient?.weightKg, 58.5);
        expect(reloadedPatient?.medicalHistory, 'Type 2 DM');

        final Case? reloadedCase = await db.casesDao.getCaseById(richCase.id);
        expect(reloadedCase?.designJson, contains('PTB'));
        expect(reloadedCase?.referralInfo, 'Dr. Nair Ortho Dept');
        expect(reloadedCase?.priority, 'urgent');
        expect(reloadedCase?.notes, 'Preserve this fabrication note');

        final List<Measurement> meas = await db.select(db.measurements).get();
        expect(meas.length, 1);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );

  testWidgets(
    'shows unsaved guard dialog on Back and places quick P&O sketch stamp with 1 tap',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 960);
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

        await tester.tap(find.text('New record').first);
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 180)),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Patient full name *'),
          'Guard Stamp Patient',
        );

        // Quick P&O stamp placement without typing dialog.
        final Finder mptStamp = find.widgetWithText(ChoiceChip, 'MPT');
        await tester.ensureVisible(mptStamp);
        await tester.tap(mptStamp);
        await tester.pumpAndSettle();

        final Finder canvas = find.byKey(
          const ValueKey<String>('clinical_sketch_canvas'),
        );
        await tester.ensureVisible(canvas);
        await tester.tapAt(tester.getCenter(canvas));
        await tester.pumpAndSettle();
        expect(find.text('Save sketch (1 marks)'), findsOneWidget);

        // Switch to Longitudinal & Sound side rough diagram sheets and stamp each.
        final Finder longTab = find.byKey(
          const ValueKey<String>('sketch_tab_longitudinal'),
        );
        await tester.ensureVisible(longTab);
        await tester.pumpAndSettle();
        await tester.tap(longTab);
        await tester.pumpAndSettle();
        await tester.ensureVisible(canvas);
        await tester.tapAt(tester.getCenter(canvas));
        await tester.pumpAndSettle();

        final Finder soundTab = find.byKey(
          const ValueKey<String>('sketch_tab_sound_side'),
        );
        await tester.ensureVisible(soundTab);
        await tester.pumpAndSettle();
        await tester.tap(soundTab);
        await tester.pumpAndSettle();
        await tester.ensureVisible(canvas);
        await tester.tapAt(tester.getCenter(canvas));
        await tester.pumpAndSettle();
        expect(find.text('Save sketch (3 marks)'), findsOneWidget);

        final Finder saveSketchBtn = find.text('Save sketch (3 marks)');
        await tester.ensureVisible(saveSketchBtn);
        await tester.tap(saveSketchBtn);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 220)),
        );
        await tester.pumpAndSettle();

        final anns = await db.select(db.anatomicalAnnotations).get();
        expect(anns.any((a) => a.annotationType == 'clinical_sketch'), isTrue);
        final String savedSketchJson =
            anns
                .firstWhere((a) => a.annotationType == 'clinical_sketch')
                .geometryJson;
        final ClinicalSketchDoc decoded = ClinicalSketchDoc.fromJsonString(
          savedSketchJson,
        );
        expect(decoded.totalMarkCount, 3);
        expect(decoded.nonEmptySheets.length, 3);
        expect(
          decoded.sheetFor(SketchSheetTab.circumference).strokes.length,
          1,
        );
        expect(decoded.sheetFor(SketchSheetTab.longitudinal).strokes.length, 1);
        expect(decoded.sheetFor(SketchSheetTab.soundSide).strokes.length, 1);

        // Dirty diagram value triggers unsaved-changes confirmation on Back.
        final Finder circ0 = find.descendant(
          of: find.byKey(const ValueKey<String>('circ_pill_0')),
          matching: find.byType(TextField),
        );
        await tester.ensureVisible(circ0);
        await tester.enterText(circ0, '13.0');
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Back to home'));
        await tester.pumpAndSettle();
        expect(find.text('Unsaved diagram values'), findsOneWidget);

        await tester.tap(find.text('Save & leave'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 240)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Guard Stamp Patient'), findsOneWidget);
        final List<Measurement> meas = await db.select(db.measurements).get();
        expect(meas.length, 1);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );

  testWidgets(
    'saves inline examination dropdowns and expanded clinical history right from unified sheet',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 960);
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

        await tester.tap(find.text('New record').first);
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 180)),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Patient full name *'),
          'Exam Dropdown Patient',
        );

        // Quick action button right below anatomical diagrams scrolls to inline Examination dropdowns.
        final Finder addExamBtn = find.text('Add examination');
        await tester.ensureVisible(addExamBtn);
        await tester.tap(addExamBtn);
        await tester.pumpAndSettle();

        final Finder skinDd = find.byKey(
          const ValueKey<String>('exam_gen_skin_condition'),
        );
        await tester.ensureVisible(skinDd);
        await tester.tap(skinDd);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Intact / healthy').last);
        await tester.pumpAndSettle();

        final Finder shapeDd = find.byKey(
          const ValueKey<String>('exam_dom_residual_limb_shape'),
        );
        await tester.ensureVisible(shapeDd);
        await tester.tap(shapeDd);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Conical').last);
        await tester.pumpAndSettle();

        // Fill inline clinical history fields.
        final Finder chiefField = find.widgetWithText(
          TextField,
          'Chief complaint',
        );
        await tester.ensureVisible(chiefField);
        await tester.enterText(chiefField, 'New BK socket fitting');

        final Finder goalsField = find.widgetWithText(
          TextField,
          'Patient goals',
        );
        await tester.ensureVisible(goalsField);
        await tester.enterText(goalsField, 'Walk to market independently');

        await tester.tap(find.text('Save record'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 240)),
        );
        await tester.pumpAndSettle();

        final assessments = await db.select(db.clinicalAssessments).get();
        expect(assessments.length, 2);
        final general = assessments.firstWhere(
          (a) => a.assessmentType == 'general',
        );
        final prosthetic = assessments.firstWhere(
          (a) => a.assessmentType == 'prosthetic',
        );
        expect(general.findingsJson, contains('Intact / healthy'));
        expect(prosthetic.findingsJson, contains('Conical'));

        final histories = await db.select(db.clinicalHistories).get();
        expect(histories.length, 1);
        expect(
          histories.first.structuredJson,
          contains('New BK socket fitting'),
        );
        expect(
          histories.first.structuredJson,
          contains('Walk to market independently'),
        );
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );
}
