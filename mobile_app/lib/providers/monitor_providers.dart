import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

/// Starts and stops the background check-in service on this phone.
abstract class MonitorControl {
  Future<void> start();
  Future<void> stop();
}

/// Uses the Android foreground service. Failures are ignored: the app still
/// works in the foreground, and the service will be started again next time.
class BackgroundMonitorControl implements MonitorControl {
  @override
  Future<void> start() async {
    try {
      // Android 13+ needs permission to show the monitoring notification.
      await Permission.notification.request();
      await FlutterBackgroundService().startService();
    } on Object {
      // Not available on this platform or device.
    }
  }

  @override
  Future<void> stop() async {
    try {
      FlutterBackgroundService().invoke('stop');
    } on Object {
      // Not running.
    }
  }
}

final monitorControlProvider = Provider<MonitorControl>((ref) {
  return BackgroundMonitorControl();
});
