import 'package:dio/dio.dart';

import '../models/api_exception.dart';

/// Result of registering this phone as a monitored device.
class DeviceRegistration {
  const DeviceRegistration({
    required this.token,
    required this.deviceName,
    required this.deviceId,
  });

  /// Token this phone uses for heartbeats.
  final String token;

  final String deviceName;

  /// The device's shareable ID, e.g. DEV-7KQ2M9XB.
  final String deviceId;
}

/// Calls the endpoints used by a monitored device itself.
class DeviceRegistrationApi {
  DeviceRegistrationApi(this._dio);

  final Dio _dio;

  /// Registers this phone under the account that issued [pairingCode].
  Future<DeviceRegistration> register({
    required String pairingCode,
    required String deviceName,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/devices/register',
        data: {'pairing_code': pairingCode, 'device_name': deviceName},
      );
      final body = response.data ?? const <String, dynamic>{};
      final token = body['token'];
      final device = body['device'];
      if (token is! String || device is! Map<String, dynamic>) {
        throw const ApiException('Unexpected response from the server.');
      }
      return DeviceRegistration(
        token: token,
        deviceName: device['device_name'] as String? ?? deviceName,
        deviceId: device['device_id'] as String? ?? '',
      );
    } on DioException catch (error) {
      throw _toException(error);
    }
  }

  /// Tells the server this phone is no longer monitored. Its token stops working.
  Future<void> unregister({required String token}) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/devices/unregister',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    } on DioException catch (error) {
      throw _toException(error);
    }
  }

  /// Tells the owner's app this device is still online.
  Future<void> heartbeat({required String token}) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/devices/heartbeat',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    } on DioException catch (error) {
      throw _toException(error);
    }
  }

  ApiException _toException(DioException error) {
    final response = error.response;
    if (response?.statusCode == 401 || response?.statusCode == 403) {
      return const ApiException(
        'This device is no longer registered. Set it up again with a new code.',
        unauthorized: true,
      );
    }
    if (response?.statusCode == 422) {
      final data = response?.data;
      if (data is Map<String, dynamic>) {
        final errors = data['errors'];
        if (errors is Map<String, dynamic> && errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) {
            return ApiException(first.first.toString());
          }
        }
      }
      return const ApiException('Check the code and try again.');
    }
    return const ApiException(
      'Could not reach the server. Check your connection and try again.',
    );
  }
}
