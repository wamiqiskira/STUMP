import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/database.dart';
import '../../../database/database_provider.dart';
import '../data/anatomy_repository.dart';
import '../domain/anatomy_models.dart';

final Provider<AnatomyViewerEngine> anatomyViewerEngineProvider =
    Provider<AnatomyViewerEngine>((Ref ref) {
      return const Procedural3dAnatomyEngine();
    });

final Provider<AnatomyRepository> anatomyRepositoryProvider =
    Provider<AnatomyRepository>((Ref ref) {
      return DriftAnatomyRepository(ref.watch(appDatabaseProvider).anatomyDao);
    });

final StreamProviderFamily<List<AnatomicalLandmark>, String>
modelLandmarksProvider = StreamProvider.family<
  List<AnatomicalLandmark>,
  String
>((Ref ref, String modelId) {
  return ref.watch(anatomyRepositoryProvider).watchLandmarksForModel(modelId);
});

final StreamProviderFamily<
  List<AnatomicalAnnotation>,
  ({String caseId, String modelId})
>
caseAnatomyAnnotationsProvider = StreamProvider.family<
  List<AnatomicalAnnotation>,
  ({String caseId, String modelId})
>((Ref ref, ({String caseId, String modelId}) key) {
  return ref
      .watch(anatomyRepositoryProvider)
      .watchCaseAnnotations(key.caseId, modelId: key.modelId);
});
