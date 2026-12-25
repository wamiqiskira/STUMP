import '../../../core/constants/clinical_constants.dart';

/// Authenticated session stored securely in OS Keystore / Keychain.
class AuthSession {
  const AuthSession({
    required this.userId,
    required this.email,
    required this.fullName,
    required this.clinicId,
    required this.clinicName,
    required this.role,
    required this.isOfflineLocalMode,
    this.accessToken,
    this.refreshToken,
    this.expiresAt,
  });

  final String userId;
  final String email;
  final String fullName;
  final String clinicId;
  final String clinicName;
  final UserRole role;
  final bool isOfflineLocalMode;
  final String? accessToken;
  final String? refreshToken;
  final DateTime? expiresAt;

  bool get isExpired {
    if (isOfflineLocalMode || expiresAt == null) return false;
    return DateTime.now().toUtc().isAfter(expiresAt!);
  }

  /// Granular UI permission helpers (authoritative enforcement lives in RLS).
  bool get canApproveClinicalRecords => switch (role) {
    UserRole.platformAdmin ||
    UserRole.clinicAdmin ||
    UserRole.prosthetist ||
    UserRole.orthotist ||
    UserRole.supervisor => true,
    UserRole.technician || UserRole.student || UserRole.readOnly => false,
  };

  bool get canEditFabrication => switch (role) {
    UserRole.platformAdmin ||
    UserRole.clinicAdmin ||
    UserRole.prosthetist ||
    UserRole.orthotist ||
    UserRole.supervisor ||
    UserRole.technician => true,
    UserRole.student || UserRole.readOnly => false,
  };

  bool get canWriteClinicalRecords => role != UserRole.readOnly;

  bool get isAdmin =>
      role == UserRole.platformAdmin || role == UserRole.clinicAdmin;

  Map<String, Object?> toStorageJson() => <String, Object?>{
    'userId': userId,
    'email': email,
    'fullName': fullName,
    'clinicId': clinicId,
    'clinicName': clinicName,
    'role': role.value,
    'isOfflineLocalMode': isOfflineLocalMode,
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'expiresAt': expiresAt?.toUtc().toIso8601String(),
  };

  factory AuthSession.fromStorageJson(Map<String, Object?> json) {
    final String rawRole = (json['role'] as String?) ?? 'read_only';
    final UserRole role = UserRole.values.firstWhere(
      (UserRole r) => r.value == rawRole,
      orElse: () => UserRole.readOnly,
    );
    final String? exp = json['expiresAt'] as String?;
    return AuthSession(
      userId: (json['userId'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ?? '',
      clinicId: (json['clinicId'] as String?) ?? '',
      clinicName: (json['clinicName'] as String?) ?? '',
      role: role,
      isOfflineLocalMode: (json['isOfflineLocalMode'] as bool?) ?? false,
      accessToken: json['accessToken'] as String?,
      refreshToken: json['refreshToken'] as String?,
      expiresAt: exp != null ? DateTime.tryParse(exp) : null,
    );
  }
}

/// Default local session used when Supabase backend is not configured.
AuthSession defaultOfflineSession({
  UserRole role = UserRole.prosthetist,
  String fullName = 'Local Clinician',
}) {
  return AuthSession(
    userId: 'local-default-clinician',
    email: 'local@offline.workstation',
    fullName: fullName,
    clinicId: 'local-default-clinic',
    clinicName: 'Local Offline Clinic',
    role: role,
    isOfflineLocalMode: true,
  );
}
