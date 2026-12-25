/// Base typed exception for P&O Clinical Studio.
sealed class AppException implements Exception {
  const AppException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

/// Raised when a local SQLite operation fails.
final class DatabaseException extends AppException {
  const DatabaseException(super.message, {super.cause});
}

/// Raised when clinical input validation fails.
final class ValidationException extends AppException {
  const ValidationException(super.message, {super.cause});
}

/// Raised when synchronization fails or encounters a conflict.
final class SyncException extends AppException {
  const SyncException(super.message, {super.cause});
}

/// Raised when a requested operation requires backend connectivity.
final class OfflineException extends AppException {
  const OfflineException(super.message, {super.cause});
}

/// Raised when authentication or role authorization fails.
final class AuthException extends AppException {
  const AuthException(super.message, {super.cause});
}
