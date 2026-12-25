import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:po_clinical_studio/database/database.dart';
import 'package:po_clinical_studio/features/cases/data/case_repository.dart';
import 'package:po_clinical_studio/features/cases/domain/case_form_data.dart';
import 'package:po_clinical_studio/features/patients/data/patient_repository.dart';
import 'package:po_clinical_studio/features/patients/domain/patient_form_data.dart';
import 'package:po_clinical_studio/features/photography/data/media_repository.dart';
import 'package:po_clinical_studio/features/photography/data/photo_storage_service.dart';
import 'package:po_clinical_studio/features/photography/domain/photo_models.dart';

class _InMemoryPhotoStorage extends PhotoStorageService {
  final Map<String, Uint8List> files = <String, Uint8List>{};

  @override
  Future<StoredMediaFile> storeOriginalBytes({
    required String patientId,
    required String photoId,
    required Uint8List bytes,
    String extension = '.jpg',
  }) async {
    final String path = 'mem://photos/$patientId/$photoId$extension';
    files[path] = Uint8List.fromList(bytes);
    return StoredMediaFile(
      localPath: path,
      sha256Checksum: computeSha256(bytes),
      byteLength: bytes.length,
    );
  }
}

void main() {
  late AppDatabase db;
  late _InMemoryPhotoStorage storage;
  late DriftMediaRepository mediaRepo;
  late DriftPatientRepository patientRepo;
  late DriftCaseRepository caseRepo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    storage = _InMemoryPhotoStorage();
    mediaRepo = DriftMediaRepository(db.mediaDao, storage: storage);
    patientRepo = DriftPatientRepository(db.patientsDao);
    caseRepo = DriftCaseRepository(db.casesDao);
    await db.patientsDao.ensureDefaultWorkspace();
    await db.casesDao.ensureDeviceCatalogSeeded();
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'annotation history supports JSON round-trip, angle calc, and undo/redo',
    () {
      PhotoAnnotationHistory history = PhotoAnnotationHistory(
        elements: const <AnnotationElement>[],
      );
      const AnnotationElement arrow = AnnotationElement(
        id: 'e1',
        tool: AnnotationTool.arrow,
        colorValue: 0xFFDC2626,
        strokeWidth: 3.0,
        points: <AnnotationPoint>[
          AnnotationPoint(x: 0.1, y: 0.2),
          AnnotationPoint(x: 0.6, y: 0.7),
        ],
      );
      const AnnotationElement angle = AnnotationElement(
        id: 'e2',
        tool: AnnotationTool.angleMarker,
        colorValue: 0xFF2563EB,
        strokeWidth: 2.5,
        points: <AnnotationPoint>[
          AnnotationPoint(x: 0.5, y: 0.0),
          AnnotationPoint(x: 0.5, y: 0.5),
          AnnotationPoint(x: 1.0, y: 0.5),
        ],
      );
      expect(angle.angleDegrees, closeTo(90.0, 0.01));

      history = history.add(arrow).add(angle);
      expect(history.elements.length, 2);
      expect(history.canUndo, isTrue);

      history = history.undo();
      expect(history.elements.length, 1);
      expect(history.canRedo, isTrue);

      history = history.redo();
      expect(history.elements.length, 2);

      final PhotoAnnotationHistory reloaded =
          PhotoAnnotationHistory.fromLayersJson(history.toLayersJson());
      expect(reloaded.elements.length, 2);
      expect(reloaded.elements.first.tool, AnnotationTool.arrow);
      expect(reloaded.elements.last.angleDegrees, closeTo(90.0, 0.01));
    },
  );

  test(
    'stores original photo with SHA-256 and keeps annotations separate',
    () async {
      final Patient patient = await patientRepo.createPatient(
        const PatientFormData(
          fullName: 'Synthetic Photo Patient',
          photographyConsent: true,
        ),
      );
      final Case c = await caseRepo.createCase(
        CaseFormData(
          patientId: patient.id,
          domain: 'orthotics',
          anatomicalRegion: 'lower_limb',
          laterality: 'left',
        ),
      );

      final Uint8List originalBytes = Uint8List.fromList(<int>[
        1,
        2,
        3,
        4,
        5,
        6,
      ]);
      final Photograph photo = await mediaRepo.captureAndSavePhoto(
        patientId: patient.id,
        caseId: c.id,
        category: PhotoCategory.anterior,
        bytes: originalBytes,
        filename: 'test.jpg',
      );

      expect(photo.sha256Checksum, isNotNull);
      expect(photo.sha256Checksum!.length, 64);
      expect(photo.consentId, isNotNull);
      expect(photo.uploadState, 'local_only');

      final PhotoAnnotationHistory h1 = PhotoAnnotationHistory(
        elements: const <AnnotationElement>[],
      ).add(
        const AnnotationElement(
          id: 'p1',
          tool: AnnotationTool.anatomicalPoint,
          colorValue: 0xFF0F766E,
          strokeWidth: 3.0,
          points: <AnnotationPoint>[AnnotationPoint(x: 0.4, y: 0.5)],
          label: 'MPT',
        ),
      );
      final PhotoAnnotation savedAnn = await mediaRepo.saveAnnotation(
        photographId: photo.id,
        history: h1,
      );
      expect(savedAnn.revision, 1);

      final PhotoAnnotation updatedAnn = await mediaRepo.saveAnnotation(
        photographId: photo.id,
        history: h1.add(
          const AnnotationElement(
            id: 'p2',
            tool: AnnotationTool.measurementLine,
            colorValue: 0xFFD97706,
            strokeWidth: 2.0,
            points: <AnnotationPoint>[
              AnnotationPoint(x: 0.2, y: 0.3),
              AnnotationPoint(x: 0.8, y: 0.3),
            ],
            measurementValue: '12.5',
            measurementUnit: 'cm',
          ),
        ),
      );
      expect(updatedAnn.revision, 2);

      // Original photo row and bytes remain completely untouched.
      final Photograph after = (await mediaRepo.getPhotoById(photo.id))!;
      expect(after.sha256Checksum, photo.sha256Checksum);
      expect(after.revision, photo.revision);
      expect(storage.files[after.localPath], originalBytes);
    },
  );

  test(
    'archiving a photo soft-deletes without dropping audit history',
    () async {
      final Patient patient = await patientRepo.createPatient(
        const PatientFormData(fullName: 'Archive Test Patient'),
      );
      final Case c = await caseRepo.createCase(
        CaseFormData(
          patientId: patient.id,
          domain: 'prosthetics',
          anatomicalRegion: 'lower_limb',
          laterality: 'right',
        ),
      );
      final Photograph photo = await mediaRepo.captureAndSavePhoto(
        patientId: patient.id,
        caseId: c.id,
        category: PhotoCategory.residualLimb,
        bytes: Uint8List.fromList(<int>[9, 8, 7]),
        filename: 'rl.jpg',
      );
      expect(photo.consentId, isNull); // no photography consent granted

      await mediaRepo.archivePhoto(photo.id);
      expect(await mediaRepo.getPhotoById(photo.id), isNull);
      final List<AuditLog> logs =
          await (db.select(db.auditLogs)
            ..where((t) => t.entityId.equals(photo.id))).get();
      expect(
        logs.map((l) => l.action),
        containsAll(<String>['create', 'delete']),
      );
    },
  );
}
