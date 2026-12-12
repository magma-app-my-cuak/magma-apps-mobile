class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.expiresAt,
    required this.isOfflinePreview,
    required this.displayName,
    this.userId = '',
    this.phoneE164,
    this.emergencyContact = '',
    this.sharingMode = 'always',
  });

  final String accessToken;
  final DateTime expiresAt;
  final bool isOfflinePreview;
  final String displayName;
  final String userId;
  final String? phoneE164;
  final String emergencyContact;
  final String sharingMode; // always | emergency_only | paused

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  AuthSession copyWith({
    String? accessToken,
    DateTime? expiresAt,
    bool? isOfflinePreview,
    String? displayName,
    String? userId,
    String? phoneE164,
    bool clearPhoneE164 = false,
    String? emergencyContact,
    String? sharingMode,
  }) {
    return AuthSession(
      accessToken: accessToken ?? this.accessToken,
      expiresAt: expiresAt ?? this.expiresAt,
      isOfflinePreview: isOfflinePreview ?? this.isOfflinePreview,
      displayName: displayName ?? this.displayName,
      userId: userId ?? this.userId,
      phoneE164: clearPhoneE164 ? null : (phoneE164 ?? this.phoneE164),
      emergencyContact: emergencyContact ?? this.emergencyContact,
      sharingMode: sharingMode ?? this.sharingMode,
    );
  }
}
