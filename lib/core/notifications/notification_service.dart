import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../firebase/firebase_bootstrap.dart';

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

  static const AndroidNotificationChannel familySos = AndroidNotificationChannel(
    'cuak_family_sos',
    'Darurat Keluarga (SOS)',
    description: 'Peringatan prioritas maksimal saat anggota keluarga mengaktifkan SOS.',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel hazardAlert = AndroidNotificationChannel(
    'cuak_hazard_alert',
    'Peringatan Bencana (MAGMA)',
    description: 'Peringatan erupsi, gempa, potensi tsunami, dan gerakan tanah dekat keluarga.',
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel generalInfo = AndroidNotificationChannel(
    'cuak_general_info',
    'Informasi Keluarga',
    description: 'Notifikasi check-in aman, ping keluarga, dan pembaruan status.',
    importance: Importance.defaultImportance,
  );
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  String? _fcmToken;

  String? get fcmToken => _fcmToken;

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
      await _local.initialize(initSettings);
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

  Future<void> _setupFcm() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        criticalAlert: true,
      );

      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      _fcmToken = await messaging.getToken();
      if (kDebugMode && _fcmToken != null) {
        debugPrint('[FCM] Device token siap (${_fcmToken!.length} chars)');
      }

      messaging.onTokenRefresh.listen((newToken) {
        _fcmToken = newToken;
      });

      // Tampilkan push notification saat aplikasi sedang terbuka (foreground)
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final title = message.notification?.title ??
            message.data['title']?.toString() ??
            'Find My CUAK';
        final body = message.notification?.body ??
            message.data['body']?.toString() ??
            'Ada pembaruan penting untuk keluarga Anda.';
        final category = message.data['category']?.toString().toLowerCase() ?? '';

        if (category == 'sos' || title.toUpperCase().contains('SOS')) {
          showSosNotification(title: title, body: body);
        } else if (category == 'hazard' ||
            category == 'tsunami' ||
            title.toLowerCase().contains('gempa') ||
            title.toLowerCase().contains('erupsi') ||
            title.toLowerCase().contains('tsunami')) {
          showHazardAlertNotification(title: title, body: body);
        } else {
          showInfoNotification(title: title, body: body);
        }
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FCM] Setup dilewati: $e');
      }
    }
  }

  Future<String?> refreshFcmToken() async {
    if (!FirebaseBootstrap.isReady) return null;
    try {
      _fcmToken = await FirebaseMessaging.instance.getToken();
      return _fcmToken;
    } catch (_) {
      return _fcmToken;
    }
  }

  Future<void> showSosNotification({
    required String title,
    required String body,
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
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }

  Future<void> showHazardAlertNotification({
    required String title,
    required String body,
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
          presentSound: true,
        ),
      ),
    );
  }

  Future<void> showInfoNotification({
    required String title,
    required String body,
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
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
        ),
      ),
    );
  }
}

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService.instance,
);
