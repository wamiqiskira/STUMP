import 'dart:typed_data';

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
import 'package:po_clinical_studio/features/photography/data/media_repository.dart';
import 'package:po_clinical_studio/features/photography/data/photo_storage_service.dart';
import 'package:po_clinical_studio/features/photography/domain/photo_models.dart';
import 'package:po_clinical_studio/features/photography/presentation/media_providers.dart';

class _FakeStorage extends PhotoStorageService {
  @override
  Future<StoredMediaFile> storeOriginalBytes({
    required String patientId,
    required String photoId,
    required Uint8List bytes,
    String extension = '.jpg',
  }) async {
    return StoredMediaFile(
      localPath: 'mem://$photoId$extension',
      sha256Checksum: computeSha256(bytes),
      byteLength: bytes.length,
    );
  }
}

void main() {
  late AppDatabase db;
  late _FakeStorage storage;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    storage = _FakeStorage();
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('opens photo gallery and saves vector annotation layer offline', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final Patient patient = await DriftPatientRepository(
      db.patientsDao,
    ).createPatient(
      const PatientFormData(
        fullName: 'Asha Photo Flow',
        photographyConsent: false,
      ),
    );
    final Case c = await DriftCaseRepository(db.casesDao).createCase(
      CaseFormData(
        patientId: patient.id,
        domain: 'orthotics',
        anatomicalRegion: 'lower_limb',
        laterality: 'right',
      ),
    );
    final Photograph photo = await DriftMediaRepository(
      db.mediaDao,
      storage: storage,
    ).captureAndSavePhoto(
      patientId: patient.id,
      caseId: c.id,
      category: PhotoCategory.anterior,
      bytes: Uint8List.fromList(<int>[1, 2, 3]),
      filename: 'anterior.jpg',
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
            photoStorageServiceProvider.overrideWithValue(storage),
          ],
          child: const PoClinicalStudioApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate Cases -> Case -> Photos
      await tester.tap(find.text('Cases').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(c.jobNumber).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Photos'));
      await tester.pumpAndSettle();

      // Consent warning shown when photography consent is absent
      expect(
        find.textContaining('Photography consent has not been recorded'),
        findsOneWidget,
      );
      expect(find.text('Anterior'), findsAtLeastNWidgets(1));

      // Open annotation screen
      await tester.tap(find.text('Anterior').last);
      await tester.pumpAndSettle();
      expect(find.text('Annotate • Anterior'), findsOneWidget);

      // Draw a pencil stroke on the canvas
      final Finder canvas = find.byKey(
        const ValueKey<String>('annotation_canvas'),
      );
      final Offset center = tester.getCenter(canvas);
      await tester.timedDragFrom(
        center.translate(-60, -20),
        const Offset(120, 40),
        const Duration(milliseconds: 200),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 vector element(s)'), findsOneWidget);

      // Save annotation layer
      await tester.tap(find.text('Save annotations'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();

      final PhotoAnnotation? saved = await db.mediaDao.getLatestAnnotation(
        photo.id,
      );
      expect(saved, isNotNull);
      expect(
        PhotoAnnotationHistory.fromLayersJson(
          saved!.layersJson,
        ).elements.length,
        1,
      );
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 20));
    }
  });
}
