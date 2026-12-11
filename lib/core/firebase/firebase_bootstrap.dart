import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../config/app_config.dart';

class FirebaseBootstrap {
  static bool _ready = false;

  static bool get isReady => _ready;

  /// Menginisialisasi Firebase untuk project `find-my-cuak`.
  /// - Jika `--dart-define=FIREBASE_API_KEY/FIREBASE_APP_ID/FIREBASE_MESSAGING_SENDER_ID` diberikan, pakai itu.
  /// - Jika tidak, otomatis membaca `android/app/google-services.json` atau `ios/Runner/GoogleService-Info.plist`.
  /// - Tidak membuat aplikasi crash bila file konfigurasi belum dipasang (Mode Demo tetap jalan).
  static Future<void> initialize() async {
    if (_ready) return;
    try {
      if (AppConfig.hasExplicitFirebaseOptions) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: AppConfig.firebaseApiKey,
            appId: AppConfig.firebaseAppId,
            messagingSenderId: AppConfig.firebaseMessagingSenderId,
            projectId: AppConfig.firebaseProjectId,
          ),
        );
      } else {
        await Firebase.initializeApp();
      }
      _ready = true;
      if (kDebugMode) {
        debugPrint(
          '[Firebase] Terhubung ke project ${AppConfig.firebaseProjectId}',
        );
      }
    } catch (_) {
      _ready = false;
      if (kDebugMode) {
        debugPrint(
          '[Firebase] google-services.json / FirebaseOptions belum dipasang; Mode Demo tetap aktif.',
        );
      }
    }
  }
}
