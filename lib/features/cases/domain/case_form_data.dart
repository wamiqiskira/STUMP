import 'dart:convert';

/// Parsed configurable design attribute field from `devices.designAttributesSchemaJson`.
class DeviceDesignAttributeSpec {
  const DeviceDesignAttributeSpec({
    required this.key,
    required this.label,
    required this.options,
  });

  final String key;
  final String label;
  final List<String> options;

  static List<DeviceDesignAttributeSpec> parseSchema(String rawJson) {
    if (rawJson.trim().isEmpty) return const <DeviceDesignAttributeSpec>[];
    try {
      final Object? decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, Object?>) {
        return const <DeviceDesignAttributeSpec>[];
      }
      final Object? fields = decoded['fields'];
      if (fields is! List<Object?>) {
        return const <DeviceDesignAttributeSpec>[];
      }
      final List<DeviceDesignAttributeSpec> result =
          <DeviceDesignAttributeSpec>[];
      for (final Object? entry in fields) {
        if (entry is! Map<String, Object?>) continue;
        final String key = (entry['key'] as String? ?? '').trim();
        final String label = (entry['label'] as String? ?? key).trim();
        if (key.isEmpty) continue;
        final List<String> options = <String>[];
        final Object? rawOpts = entry['options'];
        if (rawOpts is List<Object?>) {
          for (final Object? o in rawOpts) {
            final String s = o?.toString().trim() ?? '';
            if (s.isNotEmpty) options.add(s);
          }
        }
        result.add(
          DeviceDesignAttributeSpec(key: key, label: label, options: options),
        );
      }
      return result;
    } catch (_) {
      return const <DeviceDesignAttributeSpec>[];
    }
  }
}

/// Immutable payload for creating or updating a clinical case offline.
class CaseFormData {
  const CaseFormData({
    required this.patientId,
    required this.domain,
    required this.anatomicalRegion,
    required this.laterality,
    this.deviceId,
    this.deviceNameSnapshot,
    this.designAttributes = const <String, String>{},
    this.diagnosis,
    this.referralInfo,
    this.clinicianId,
    this.technicianId,
    this.priority = 'routine',
    this.registrationDate,
    this.notes,
  });

  final String patientId;
  final String domain;
  final String anatomicalRegion;
  final String? deviceId;
  final String? deviceNameSnapshot;
  final Map<String, String> designAttributes;
  final String laterality;
  final String? diagnosis;
  final String? referralInfo;
  final String? clinicianId;
  final String? technicianId;
  final String priority;
  final DateTime? registrationDate;
  final String? notes;
}
