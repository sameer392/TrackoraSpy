import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/family_device.dart';
import '../services/device_api.dart';
import 'auth_providers.dart';

final deviceApiProvider = Provider<DeviceApi>((ref) {
  return DeviceApi(ref.watch(dioProvider));
});

/// Loads the signed-in account's devices, supports pull-to-refresh, and
/// enrolls new devices.
class DevicesController extends AsyncNotifier<List<FamilyDevice>> {
  @override
  Future<List<FamilyDevice>> build() => _load();

  Future<String> _requireToken() async {
    final token = await ref.read(tokenStorageProvider).readToken();
    if (token == null) {
      throw const DeviceApiException(
        'Your session has expired. Please sign in again.',
        unauthorized: true,
      );
    }
    return token;
  }

  Future<List<FamilyDevice>> _load() async {
    final token = await _requireToken();
    return ref.read(deviceApiProvider).listDevices(token: token);
  }

  /// Reloads the list. Keeps the previous list visible while loading.
  Future<void> refresh() async {
    state = await AsyncValue.guard(_load);
  }

  /// Enrolls a device, then reloads the list.
  ///
  /// Throws [DeviceApiException] if the server rejects the device; the
  /// list is left unchanged in that case.
  Future<void> enroll({
    required String deviceName,
    required String deviceId,
    required String status,
  }) async {
    final token = await _requireToken();
    await ref.read(deviceApiProvider).enrollDevice(
          token: token,
          deviceName: deviceName,
          deviceId: deviceId,
          status: status,
        );
    await refresh();
  }
}

final devicesControllerProvider =
    AsyncNotifierProvider<DevicesController, List<FamilyDevice>>(
  DevicesController.new,
);
