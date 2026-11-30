import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api_config.dart';

/// Channel for live-view alerts. High importance so Android shows them over
/// the lock screen and other apps.
const liveViewChannelId = 'live_view_requests';
const liveViewNotificationId = 4001;

final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();

/// Runs when a push arrives while the app is closed or in the background.
/// A live-view request opens a full-screen alert, which brings the app to the
/// front so the camera can start.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  if (message.data['type'] == 'live_view') {
    await showLiveViewAlert(message.data['session_id'] ?? '');
  }
}

/// Shows a full-screen alert that opens TrackoraSpy on the monitored phone.
Future<void> showLiveViewAlert(String sessionId) async {
  await _notifications.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_bg_service_small'),
    ),
  );
  await _notifications
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(
        const AndroidNotificationChannel(
          liveViewChannelId,
          'Live view requests',
          description: 'Shown when the owner asks to watch this phone.',
          importance: Importance.max,
        ),
      );
  await _notifications.show(
    id: liveViewNotificationId,
    title: 'Live view requested',
    body: 'Opening the camera for the owner of this phone.',
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        liveViewChannelId,
        'Live view requests',
        importance: Importance.max,
        priority: Priority.max,
        fullScreenIntent: true,
        autoCancel: true,
        category: AndroidNotificationCategory.call,
      ),
    ),
    payload: sessionId,
  );
}

/// Sends this phone's Firebase token to the server, so the server can wake
/// the phone for live-view requests. Failures are ignored and retried on the
/// next start.
Future<void> registerPushToken({required String deviceToken}) async {
  try {
    // getToken() is deprecated in firebase_messaging 17.x, but it is the only
    // call that returns the FCM token the server sends to. The suggested
    // replacement, onRegistered, emits the Firebase Installation ID, which
    // FCM does not accept as a message target. Keep this until the server
    // is changed and approved.
    // ignore: deprecated_member_use
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null) {
      return;
    }
    await _pushTokenDio().post<Map<String, dynamic>>(
      '/devices/push-token',
      data: {'push_token': token},
      options: Options(headers: {'Authorization': 'Bearer $deviceToken'}),
    );
  } on Object {
    // Offline or Firebase not available; try again next time.
  }
}

Dio _pushTokenDio() => Dio(BaseOptions(
      baseUrl: apiBaseUrl,
      headers: const {'Accept': 'application/json'},
      connectTimeout: const Duration(seconds: 10),
    ));
