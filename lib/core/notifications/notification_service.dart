import 'dart:async';
import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../firebase/firebase_bootstrap.dart';
import 'notification_gateway.dart';

export 'notification_gateway.dart';

/// Handler background FCM wajib top-level dengan @pragma('vm:entry-point').
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await FirebaseBootstrap.initialize();
  if (kDebugMode) {
    debugPrint('[FCM Background] messageId=${message.messageId}');
  }
}

/// 3 Channel notifikasi Android terpisah sesuai PRD FR-04.4:
/// 1) Darurat Keluarga (SOS) — prioritas maksimal
/// 2) Peringatan Bencana (MAGMA) — prioritas tinggi
/// 3) Informasi — prioritas normal
class CuakNotificationChannels {
  const CuakNotificationChannels._();

  static const AndroidNotificationChannel familySos =
      AndroidNotificationChannel(
    'cuak_family_sos',
    'Darurat Keluarga (SOS)',
    description:
        'Peringatan prioritas maksimal saat anggota keluarga mengaktifkan SOS.',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel hazardAlert =
      AndroidNotificationChannel(
    'cuak_hazard_alert',
    'Peringatan Bencana (MAGMA)',
    description:
        'Peringatan erupsi, gempa, potensi tsunami, dan gerakan tanah dekat keluarga.',
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel generalInfo =
      AndroidNotificationChannel(
    'cuak_general_info',
    'Informasi Keluarga',
    description: 'Notifikasi check-in aman, ping keluarga, dan pembaruan status.',
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
  );
}

class NotificationService implements NotificationGateway {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  final StreamController<String> _tokenRefreshController =
      StreamController<String>.broadcast();
  final StreamController<NotificationTapPayload> _tapController =
      StreamController<NotificationTapPayload>.broadcast();
  bool _initialized = false;
  String? _fcmToken;

  @override
  String? get fcmToken => _fcmToken;

  @override
  String get platformName {
    if (kIsWeb) return 'web';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    return 'android';
  }

  @override
  Stream<String> get onTokenRefresh => _tokenRefreshController.stream;

  @override
  Stream<NotificationTapPayload> get onNotificationTap => _tapController.stream;

  Future<void> initialize() async {
    if (_initialized) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: iosInit,
    );

    try {
      await _local.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _handleLocalNotificationTap,
      );
      final androidPlugin = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(
          CuakNotificationChannels.familySos,
        );
        await androidPlugin.createNotificationChannel(
          CuakNotificationChannels.hazardAlert,
        );
        await androidPlugin.createNotificationChannel(
          CuakNotificationChannels.generalInfo,
        );
        await androidPlugin.requestNotificationsPermission();
      }
      _initialized = true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[Notif] Gagal init local notifications: $e');
      }
    }

    if (FirebaseBootstrap.isReady) {
      await _setupFcm();
    }
  }

  void _handleLocalNotificationTap(NotificationResponse response) {
    final raw = response.payload;
    if (raw == null || raw.isEmpty) return;
    final parsed = _parsePayloadJson(raw);
    if (parsed != null) {
      _tapController.add(parsed);
    }
  }

  NotificationTapPayload? _parsePayloadJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return NotificationTapPayload.fromDataMap(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {
      // Abaikan payload notifikasi lokal yang korup.
    }
    return null;
  }

  Future<void> _setupFcm() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        criticalAlert: true,
      );

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        await messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // Pasang listener terlebih dahulu agar tetap aktif meski token APNs iOS
      // belum selesai diterima saat detik pertama cold start.
      messaging.onTokenRefresh.listen((newToken) {
        _fcmToken = newToken;
        if (newToken.trim().isNotEmpty) {
          _tokenRefreshController.add(newToken);
        }
      });

      // Tampilkan push notification saat aplikasi sedang terbuka (foreground)
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        // Di iOS, jika payload memiliki `notification` block, sistem sudah
        // menampilkannya lewat setForegroundNotificationPresentationOptions.
        final isIosNativeBanner = !kIsWeb &&
            defaultTargetPlatform == TargetPlatform.iOS &&
            message.notification != null;
        if (isIosNativeBanner) return;

        final title = message.notification?.title ??
            message.data['title']?.toString() ??
            'Find My CUAK';
        final body = message.notification?.body ??
            message.data['body']?.toString() ??
            'Ada pembaruan penting untuk keluarga Anda.';
        final eventType = (message.data['event_type'] ??
                message.data['type'] ??
                message.data['category'] ??
                '')
            .toString()
            .trim()
            .toLowerCase();

        if (eventType == 'sos_started' ||
            eventType == 'sos' ||
            title.toUpperCase().contains('SOS')) {
          showSosNotification(title: title, body: body, data: message.data);
        } else if (eventType == 'magma_hazard' ||
            eventType == 'hazard' ||
            eventType == 'tsunami' ||
            title.toLowerCase().contains('gempa') ||
            title.toLowerCase().contains('erupsi') ||
            title.toLowerCase().contains('tsunami')) {
          showHazardAlertNotification(
            title: title,
            body: body,
            data: message.data,
          );
        } else {
          showInfoNotification(title: title, body: body, data: message.data);
        }
      });

      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _tapController.add(NotificationTapPayload.fromDataMap(message.data));
      });

      // Ambil token FCM tanpa memblokir startup (terutama menunggu APNs di iOS).
      unawaited(_fetchFcmTokenSafely(emitOnSuccess: true));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FCM] Setup dilewati: $e');
      }
    }
  }

  Future<String?> _fetchFcmTokenSafely({bool emitOnSuccess = false}) async {
    if (!FirebaseBootstrap.isReady) return null;
    try {
      final messaging = FirebaseMessaging.instance;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        String? apnsToken = await messaging.getAPNSToken();
        for (var i = 0; apnsToken == null && i < 12; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
          apnsToken = await messaging.getAPNSToken();
        }
        if (apnsToken == null) {
          if (kDebugMode) {
            debugPrint('[FCM] APNs token belum tersedia di iOS.');
          }
          return _fcmToken;
        }
      }
      final token = await messaging.getToken();
      if (token != null && token.trim().isNotEmpty) {
        final changed = _fcmToken != token;
        _fcmToken = token;
        if (kDebugMode) {
          debugPrint('[FCM] Device token siap (${token.length} chars)');
        }
        if (emitOnSuccess && changed) {
          _tokenRefreshController.add(token);
        }
      }
      return _fcmToken;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FCM] Gagal mengambil token: $e');
      }
      return _fcmToken;
    }
  }

  @override
  Future<NotificationTapPayload?> getInitialTap() async {
    if (FirebaseBootstrap.isReady) {
      try {
        final initialMessage =
            await FirebaseMessaging.instance.getInitialMessage();
        if (initialMessage != null) {
          return NotificationTapPayload.fromDataMap(initialMessage.data);
        }
      } catch (_) {
        // Abaikan jika FirebaseMessaging belum siap.
      }
    }
    if (_initialized) {
      try {
        final launchDetails = await _local.getNotificationAppLaunchDetails();
        final rawPayload = launchDetails?.notificationResponse?.payload;
        if ((launchDetails?.didNotificationLaunchApp ?? false) &&
            rawPayload != null &&
            rawPayload.isNotEmpty) {
          return _parsePayloadJson(rawPayload);
        }
      } catch (_) {
        // Abaikan jika plugin notifikasi lokal tidak tersedia.
      }
    }
    return null;
  }

  @override
  Future<String?> refreshFcmToken() => _fetchFcmTokenSafely();

  @override
  Future<void> showSosNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    if (!_initialized) return;
    await _local.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          CuakNotificationChannels.familySos.id,
          CuakNotificationChannels.familySos.name,
          channelDescription: CuakNotificationChannels.familySos.description,
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          ticker: 'Darurat SOS Keluarga',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentList: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: data != null ? jsonEncode(data) : null,
    );
  }

  @override
  Future<void> showHazardAlertNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    if (!_initialized) return;
    await _local.show(
      (DateTime.now().millisecondsSinceEpoch ~/ 1000) + 1,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          CuakNotificationChannels.hazardAlert.id,
          CuakNotificationChannels.hazardAlert.name,
          channelDescription: CuakNotificationChannels.hazardAlert.description,
          importance: Importance.high,
          priority: Priority.high,
          ticker: 'Peringatan Bencana MAGMA',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentList: true,
          presentSound: true,
        ),
      ),
      payload: data != null ? jsonEncode(data) : null,
    );
  }

  @override
  Future<void> showInfoNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    if (!_initialized) return;
    await _local.show(
      (DateTime.now().millisecondsSinceEpoch ~/ 1000) + 2,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          CuakNotificationChannels.generalInfo.id,
          CuakNotificationChannels.generalInfo.name,
          channelDescription: CuakNotificationChannels.generalInfo.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentList: true,
          presentSound: true,
        ),
      ),
      payload: data != null ? jsonEncode(data) : null,
    );
  }
}
