import 'dart:convert';

/// Outcome of comparing local and remote record revisions.
enum ConflictResolutionStrategy {
  noConflict,
  acceptRemote,
  requireManualReview,
}

/// Single conflicting field between local dirty state and remote server revision.
class FieldConflictDiff {
  const FieldConflictDiff({
    required this.field,
    required this.localValue,
    required this.remoteValue,
  });

  final String field;
  final String localValue;
  final String remoteValue;
}

/// Optimistic concurrency helper preventing silent overwrite of clinical data.
class ConflictResolver {
  const ConflictResolver();

  ConflictResolutionStrategy evaluate({
    required String entityType,
    required int localBaseRevision,
    required int remoteRevision,
    required bool localDirty,
  }) {
    if (!localDirty) {
      return ConflictResolutionStrategy.acceptRemote;
    }
    if (remoteRevision <= localBaseRevision) {
      return ConflictResolutionStrategy.noConflict;
    }
    // Clinical measurements, notes, histories, and assessments must never
    // be silently overwritten.
    return ConflictResolutionStrategy.requireManualReview;
  }

  /// Computes field-level diffs between local and remote JSON payloads so
  /// authorized clinicians can inspect both versions before resolving.
  List<FieldConflictDiff> computeFieldDiffs({
    required String localPayloadJson,
    required String remotePayloadJson,
  }) {
    final Map<String, Object?> local = _decodeMap(localPayloadJson);
    final Map<String, Object?> remote = _decodeMap(remotePayloadJson);
    final Set<String> keys = <String>{...local.keys, ...remote.keys};
    final List<FieldConflictDiff> diffs = <FieldConflictDiff>[];

    for (final String key in keys.toList()..sort()) {
      final String lv = _stringify(local[key]);
      final String rv = _stringify(remote[key]);
      if (lv != rv) {
        diffs.add(
          FieldConflictDiff(field: key, localValue: lv, remoteValue: rv),
        );
      }
    }
    return diffs;
  }

  Map<String, Object?> _decodeMap(String raw) {
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) return decoded;
    } catch (_) {
      // ignore malformed JSON
    }
    return const <String, Object?>{};
  }

  String _stringify(Object? value) {
    if (value == null) return '—';
    if (value is String) return value.isEmpty ? '—' : value;
    return jsonEncode(value);
  }
}
