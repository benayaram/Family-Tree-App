import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'api_service.dart';

/// Background message handler - must be top-level function
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('📩 FCM Background message: ${message.messageId}');
  debugPrint('   Title: ${message.notification?.title}');
  debugPrint('   Body: ${message.notification?.body}');
}

class NotificationService {
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;

    try {
      final messaging = FirebaseMessaging.instance;

      // 1. Set background message handler
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

      // 2. Request permission
      final settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      debugPrint(
        '🔔 FCM permission: ${settings.authorizationStatus}',
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        // 3. Listen for foreground messages
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          debugPrint('📩 FCM Foreground message: ${message.messageId}');
          if (message.notification != null) {
            debugPrint('   Title: ${message.notification!.title}');
            debugPrint('   Body: ${message.notification!.body}');
          }
        });

        // 4. Handle notification tap when app is in background
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
          debugPrint('📲 FCM notification tapped: ${message.messageId}');
        });

        // 5. Get and register FCM token
        await registerDeviceToken(messaging);

        // 6. Refresh token listener
        messaging.onTokenRefresh.listen((token) async {
          debugPrint('🔄 FCM token refreshed');
          await _uploadToken(token);
        });

        _initialized = true;
        debugPrint('✅ Firebase Messaging initialized successfully');
      } else {
        debugPrint('⚠️ FCM permission denied by user');
      }
    } catch (e) {
      debugPrint('❌ FCM initialization error: $e');
    }
  }

  static Future<void> registerDeviceToken(
      [FirebaseMessaging? messagingInstance]) async {
    try {
      final messaging = messagingInstance ?? FirebaseMessaging.instance;
      final token = await messaging.getToken();
      if (token != null) {
        debugPrint('📱 FCM Device Token: ${token.substring(0, 20)}...');
        await _uploadToken(token);
      }
    } catch (e) {
      debugPrint('❌ FCM token registration error: $e');
    }
  }

  static Future<void> _uploadToken(String token) async {
    try {
      if (ApiService.token != null) {
        await ApiService.saveFcmToken(token);
        debugPrint('✅ FCM token saved to backend');
      }
    } catch (e) {
      debugPrint('❌ FCM token save error: $e');
    }
  }
}
