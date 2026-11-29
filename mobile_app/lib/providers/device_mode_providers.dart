import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/api_exception.dart';
import '../services/device_registration_api.dart';
import '../services/pairing_api.dart';
import '../services/push_service.dart';
import 'auth_providers.dart';
import 'monitor_providers.dart';

final pairingApiProvider = Provider<PairingApi>((ref) {
  return PairingApi(ref.watch(dioProvider));
});

final deviceRegistrationApiProvider = Provider<DeviceRegistrationApi>((ref) {
  return DeviceRegistrationApi(ref.watch(dioProvider));
});

enum DeviceModeStatus { restoring, notRegistered, registered }

class DeviceModeState {
  const DeviceModeState({required this.status, this.token, this.deviceId});

  final DeviceModeStatus status;

  /// Device token, present only when registered.
  final String? token;

  /// Shareable device ID, known only for this session after registration.
  final String? deviceId;
}

/// Whether this phone is registered as a monitored device, and its token.
class DeviceModeController extends Notifier<DeviceModeState> {
  @override
  DeviceModeState build() {
    Future.microtask(_restore);
    return const DeviceModeState(status: DeviceModeStatus.restoring);
  }

  Future<void> _restore() async {
    final token = await ref.read(tokenStorageProvider).readDeviceToken();
    if (token == null) {
      state = const DeviceModeState(status: DeviceModeStatus.notRegistered);
      return;
    }
    state = DeviceModeState(status: DeviceModeStatus.registered, token: token);
    // Keep checking in after the app was closed and reopened.
    await ref.read(monitorControlProvider).start();
    await registerPushToken(deviceToken: token);
  }

  /// Registers this phone with a pairing code from the owner's app.
  /// Throws [ApiException] if the code is rejected.
  Future<void> register({required String pairingCode, required String deviceName}) async {
    final result = await ref.read(deviceRegistrationApiProvider).register(
          pairingCode: pairingCode,
          deviceName: deviceName,
        );
    await ref.read(tokenStorageProvider).saveDeviceToken(result.token);
    await registerPushToken(deviceToken: result.token);
    await ref.read(monitorControlProvider).start();
    state = DeviceModeState(
      status: DeviceModeStatus.registered,
      token: result.token,
      deviceId: result.deviceId,
    );
  }

  /// Stops this phone acting as a monitored device.
  Future<void> forget() async {
    await ref.read(monitorControlProvider).stop();
    final token = state.token;
    if (token != null) {
      try {
        await ref.read(deviceRegistrationApiProvider).unregister(token: token);
      } on ApiException {
        // Still stop locally; the owner will see the phone as offline.
      }
    }
    await ref.read(tokenStorageProvider).deleteDeviceToken();
    state = const DeviceModeState(status: DeviceModeStatus.notRegistered);
  }
}

final deviceModeControllerProvider =
    NotifierProvider<DeviceModeController, DeviceModeState>(
  DeviceModeController.new,
);
