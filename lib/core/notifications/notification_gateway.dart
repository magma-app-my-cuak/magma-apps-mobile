class NotificationTapPayload {
  const NotificationTapPayload({
    required this.eventType,
    this.familyId,
    this.sosId,
    this.pingId,
    this.hazardType,
    this.sourceId,
    this.lat,
    this.lng,
    this.title,
    this.body,
    this.rawData = const <String, dynamic>{},
  });

  final String eventType; // sos_started | family_ping | magma_hazard | info
  final String? familyId;
  final String? sosId;
  final String? pingId;
  final String? hazardType;
  final String? sourceId;
  final double? lat;
  final double? lng;
  final String? title;
  final String? body;
  final Map<String, dynamic> rawData;

  factory NotificationTapPayload.fromDataMap(Map<String, dynamic> data) {
    final rawType =
        (data['event_type'] ?? data['type'] ?? data['category'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
    final normalizedType = switch (rawType) {
      'sos' || 'sos_started' => 'sos_started',
      'ping' || 'family_ping' => 'family_ping',
      'hazard' || 'magma_hazard' || 'tsunami' => 'magma_hazard',
      _ => rawType.isEmpty ? 'info' : rawType,
    };
    return NotificationTapPayload(
      eventType: normalizedType,
      familyId: data['family_id']?.toString(),
      sosId: data['sos_id']?.toString(),
      pingId: data['ping_id']?.toString(),
      hazardType: data['hazard_type']?.toString(),
      sourceId: data['source_id']?.toString(),
      lat: _parseDouble(data['lat']),
      lng: _parseDouble(data['lng']),
      title: data['title']?.toString(),
      body: data['body']?.toString(),
      rawData: Map<String, dynamic>.from(data),
    );
  }

  static double? _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

abstract class NotificationGateway {
  String? get fcmToken;
  String get platformName;
  Stream<String> get onTokenRefresh;
  Stream<NotificationTapPayload> get onNotificationTap;
  Future<NotificationTapPayload?> getInitialTap();
  Future<String?> refreshFcmToken();
  Future<void> showSosNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  });
  Future<void> showHazardAlertNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  });
  Future<void> showInfoNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  });
}
