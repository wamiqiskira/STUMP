import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/database.dart';
import '../../../database/database_provider.dart';
import '../data/media_repository.dart';
import '../data/photo_storage_service.dart';

final Provider<PhotoStorageService> photoStorageServiceProvider =
    Provider<PhotoStorageService>((Ref ref) => LocalPhotoStorageService());

final Provider<MediaRepository> mediaRepositoryProvider =
    Provider<MediaRepository>((Ref ref) {
      final AppDatabase db = ref.watch(appDatabaseProvider);
      final PhotoStorageService storage = ref.watch(
        photoStorageServiceProvider,
      );
      return DriftMediaRepository(db.mediaDao, storage: storage);
    });

final StreamProviderFamily<List<Photograph>, String> casePhotosProvider =
    StreamProvider.family<List<Photograph>, String>((Ref ref, String caseId) {
      return ref.watch(mediaRepositoryProvider).watchCasePhotos(caseId);
    });

final StreamProviderFamily<List<Photograph>, String> patientPhotosProvider =
    StreamProvider.family<List<Photograph>, String>((
      Ref ref,
      String patientId,
    ) {
      return ref.watch(mediaRepositoryProvider).watchPatientPhotos(patientId);
    });

final StreamProviderFamily<PhotoAnnotation?, String>
latestPhotoAnnotationProvider = StreamProvider.family<PhotoAnnotation?, String>(
  (Ref ref, String photographId) {
    return ref
        .watch(mediaRepositoryProvider)
        .watchLatestAnnotation(photographId);
  },
);
