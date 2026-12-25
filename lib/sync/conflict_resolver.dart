/// Outcome of comparing local and remote record revisions.
enum ConflictResolutionStrategy {
  noConflict,
  acceptRemote,
  requireManualReview,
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
}
