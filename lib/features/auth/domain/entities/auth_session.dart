class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.expiresAt,
    required this.isOfflinePreview,
    required this.displayName,
    this.emergencyContact = '',
  });

  final String accessToken;
  final DateTime expiresAt;
  final bool isOfflinePreview;
  final String displayName;
  final String emergencyContact;

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  AuthSession copyWith({
    String? accessToken,
    DateTime? expiresAt,
    bool? isOfflinePreview,
    String? displayName,
    String? emergencyContact,
  }) {
    return AuthSession(
      accessToken: accessToken ?? this.accessToken,
      expiresAt: expiresAt ?? this.expiresAt,
      isOfflinePreview: isOfflinePreview ?? this.isOfflinePreview,
      displayName: displayName ?? this.displayName,
      emergencyContact: emergencyContact ?? this.emergencyContact,
    );
  }
}
