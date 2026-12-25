import '../../../core/constants/clinical_constants.dart';
import '../../../database/daos/cases_dao.dart';
import '../../../database/database.dart';
import '../domain/case_form_data.dart';

/// Backend-agnostic repository interface for clinical cases & device catalog.
abstract interface class CaseRepository {
  Stream<List<DeviceCategory>> watchCategories({
    String? domain,
    bool includeInactive = false,
  });
  Stream<List<Device>> watchDevices({
    String? categoryId,
    String? domain,
    String? anatomicalRegion,
    bool includeInactive = false,
  });
  Future<Device?> getDeviceById(String deviceId);
  Future<DeviceCategory> createCustomCategory({
    required String domain,
    required String anatomicalRegion,
    required String name,
    String? code,
    String? parentId,
  });
  Future<Device> createCustomDevice({
    required String categoryId,
    required String name,
    String? code,
    String? description,
    Map<String, Object?>? designSchema,
  });
  Future<Device> updateDevice({
    required String deviceId,
    required String name,
    String? description,
    bool? isActive,
    Map<String, Object?>? designSchema,
  });

  Future<String> previewNextJobNumber(String patientId);
  Stream<List<CaseListItem>> watchCases({
    String query = '',
    String? domainFilter,
    String? statusFilter,
    String? priorityFilter,
    CaseSort sort = CaseSort.recentlyUpdated,
  });
  Stream<CaseListItem?> watchCaseById(String caseId);
  Future<Case?> getCaseById(String caseId);
  Stream<List<AuditLog>> watchCaseHistory(String caseId);
  Future<Case> createCase(CaseFormData data);
  Future<Case> updateCase({required String caseId, required CaseFormData data});
  Future<Case> transitionCaseStatus({
    required String caseId,
    required CaseStatus newStatus,
    String? notes,
  });
}

/// Offline-first Drift SQLite implementation of [CaseRepository].
class DriftCaseRepository implements CaseRepository {
  DriftCaseRepository(this._dao);

  final CasesDao _dao;

  @override
  Stream<List<DeviceCategory>> watchCategories({
    String? domain,
    bool includeInactive = false,
  }) => _dao.watchCategories(domain: domain, includeInactive: includeInactive);

  @override
  Stream<List<Device>> watchDevices({
    String? categoryId,
    String? domain,
    String? anatomicalRegion,
    bool includeInactive = false,
  }) => _dao.watchDevices(
    categoryId: categoryId,
    domain: domain,
    anatomicalRegion: anatomicalRegion,
    includeInactive: includeInactive,
  );

  @override
  Future<Device?> getDeviceById(String deviceId) =>
      _dao.getDeviceById(deviceId);

  @override
  Future<DeviceCategory> createCustomCategory({
    required String domain,
    required String anatomicalRegion,
    required String name,
    String? code,
    String? parentId,
  }) => _dao.createCustomCategory(
    domain: domain,
    anatomicalRegion: anatomicalRegion,
    name: name,
    code: code,
    parentId: parentId,
  );

  @override
  Future<Device> createCustomDevice({
    required String categoryId,
    required String name,
    String? code,
    String? description,
    Map<String, Object?>? designSchema,
  }) => _dao.createCustomDevice(
    categoryId: categoryId,
    name: name,
    code: code,
    description: description,
    designSchema: designSchema,
  );

  @override
  Future<Device> updateDevice({
    required String deviceId,
    required String name,
    String? description,
    bool? isActive,
    Map<String, Object?>? designSchema,
  }) => _dao.updateDevice(
    deviceId: deviceId,
    name: name,
    description: description,
    isActive: isActive,
    designSchema: designSchema,
  );

  @override
  Future<String> previewNextJobNumber(String patientId) =>
      _dao.previewNextJobNumber(patientId);

  @override
  Stream<List<CaseListItem>> watchCases({
    String query = '',
    String? domainFilter,
    String? statusFilter,
    String? priorityFilter,
    CaseSort sort = CaseSort.recentlyUpdated,
  }) => _dao.watchCases(
    query: query,
    domainFilter: domainFilter,
    statusFilter: statusFilter,
    priorityFilter: priorityFilter,
    sort: sort,
  );

  @override
  Stream<CaseListItem?> watchCaseById(String caseId) =>
      _dao.watchCaseById(caseId);

  @override
  Future<Case?> getCaseById(String caseId) => _dao.getCaseById(caseId);

  @override
  Stream<List<AuditLog>> watchCaseHistory(String caseId) =>
      _dao.watchCaseHistory(caseId);

  @override
  Future<Case> createCase(CaseFormData data) => _dao.createCaseAtomic(data);

  @override
  Future<Case> updateCase({
    required String caseId,
    required CaseFormData data,
  }) => _dao.updateCaseAtomic(caseId: caseId, data: data);

  @override
  Future<Case> transitionCaseStatus({
    required String caseId,
    required CaseStatus newStatus,
    String? notes,
  }) => _dao.transitionCaseStatus(
    caseId: caseId,
    newStatus: newStatus,
    notes: notes,
  );
}
