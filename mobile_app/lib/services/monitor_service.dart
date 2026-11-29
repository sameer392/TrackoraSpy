import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_background_service/flutter_background_service.dart';

import 'api_config.dart';
import 'device_registration_api.dart';
import 'token_storage.dart';

/// Keeps a monitored phone checking in while the app is in the background.
///
/// Runs as an Android foreground service with a visible notification, so
/// Android does not stop it. The service sends a check-in every minute with
/// the device token and updates the notification with the last check-in time.
const monitorNotificationId = 888;
const checkInInterval = Duration(minutes: 1);

/// Call once at app start, before the service is started.
Future<void> configureMonitorService() async {
  await FlutterBackgroundService().configure(
    androidConfiguration: AndroidConfiguration(
      onStart: monitorServiceEntry,
      autoStart: false,
      isForegroundMode: true,
      initialNotificationTitle: 'TrackoraSpy',
      initialNotificationContent: 'This phone is registered for monitoring.',
      foregroundServiceNotificationId: monitorNotificationId,
      foregroundServiceTypes: [AndroidForegroundType.dataSync],
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: monitorServiceEntry,
      onBackground: _iosBackground,
    ),
  );
}

/// Runs in the background isolate. Sends check-ins until stopped.
@pragma('vm:entry-point')
Future<void> monitorServiceEntry(ServiceInstance service) async {
  if (service is AndroidServiceInstance) {
    await service.setAsForegroundService();
  }

  final token = await TokenStorage().readDeviceToken();
  if (token == null) {
    service.stopSelf();
    return;
  }

  final api = DeviceRegistrationApi(
    Dio(BaseOptions(baseUrl: apiBaseUrl, connectTimeout: const Duration(seconds: 10))),
  );

  Future<void> checkIn() async {
    try {
      await api.heartbeat(token: token);
      final time = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      if (service is AndroidServiceInstance) {
        await service.setForegroundNotificationInfo(
          title: 'TrackoraSpy: monitoring active',
          content: 'Last check-in ${two(time.hour)}:${two(time.minute)}',
        );
      }
    } on Object {
      // The device may be offline; the next check-in will try again.
    }
  }

  await checkIn();
  final timer = Timer.periodic(checkInInterval, (_) => checkIn());

  service.on('stop').listen((_) {
    timer.cancel();
    service.stopSelf();
  });
}

@pragma('vm:entry-point')
Future<bool> _iosBackground(ServiceInstance service) async => true;
