import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/database.dart';
import '../../../database/database_provider.dart';
import '../data/measurement_repository.dart';
import '../domain/measurement_models.dart';

final Provider<MeasurementRepository> measurementRepositoryProvider =
    Provider<MeasurementRepository>((Ref ref) {
      return DriftMeasurementRepository(
        ref.watch(appDatabaseProvider).measurementsDao,
      );
    });

class TemplateSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value;
  void clear() => state = '';
}

final NotifierProvider<TemplateSearchQueryNotifier, String>
templateSearchQueryProvider =
    NotifierProvider<TemplateSearchQueryNotifier, String>(
      TemplateSearchQueryNotifier.new,
    );

class TemplateDomainFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setDomain(String? value) => state = value;
}

final NotifierProvider<TemplateDomainFilterNotifier, String?>
templateDomainFilterProvider =
    NotifierProvider<TemplateDomainFilterNotifier, String?>(
      TemplateDomainFilterNotifier.new,
    );

class TemplateStatusFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setStatus(String? value) => state = value;
}

final NotifierProvider<TemplateStatusFilterNotifier, String?>
templateStatusFilterProvider =
    NotifierProvider<TemplateStatusFilterNotifier, String?>(
      TemplateStatusFilterNotifier.new,
    );

final StreamProvider<List<TemplateWithFields>> templateListProvider =
    StreamProvider<List<TemplateWithFields>>((Ref ref) {
      return ref
          .watch(measurementRepositoryProvider)
          .watchTemplates(
            query: ref.watch(templateSearchQueryProvider),
            domain: ref.watch(templateDomainFilterProvider),
            reviewStatus: ref.watch(templateStatusFilterProvider),
          );
    });

final StreamProviderFamily<List<Measurement>, String> caseMeasurementsProvider =
    StreamProvider.family<List<Measurement>, String>((Ref ref, String caseId) {
      return ref
          .watch(measurementRepositoryProvider)
          .watchCaseMeasurements(caseId);
    });

final StreamProviderFamily<List<MeasurementRevision>, String>
measurementRevisionsProvider =
    StreamProvider.family<List<MeasurementRevision>, String>((
      Ref ref,
      String measurementId,
    ) {
      return ref
          .watch(measurementRepositoryProvider)
          .watchMeasurementRevisions(measurementId);
    });
