import 'package:dio/dio.dart';

import '../models/family_device.dart';

/// Calls the device endpoints of the backend API.
class DeviceApi {
  DeviceApi(this._dio);

  final Dio _dio;

  /// Enrolls a new device under the account that [token] belongs to.
  ///
  /// Throws [DeviceApiException] with the server's validation message when
  /// the input is rejected (for example, a duplicate device ID).
  Future<FamilyDevice> enrollDevice({
    required String token,
    required String deviceName,
    required String deviceId,
    required String status,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/devices',
        data: {
          'device_name': deviceName,
          'device_id': deviceId,
          'status': status,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final body = response.data ?? const <String, dynamic>{};
      final data = body['data'];
      if (data is! Map<String, dynamic>) {
        throw const DeviceApiException('Unexpected response from the server.');
      }
      return FamilyDevice.fromJson(data);
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401) {
        throw const DeviceApiException(
          'Your session has expired. Please sign in again.',
          unauthorized: true,
        );
      }
      if (status == 422) {
        throw DeviceApiException(_validationMessage(error.response?.data));
      }
      throw const DeviceApiException(
        'Could not enroll the device. Check your connection and try again.',
      );
    }
  }

  /// Returns the first validation message from a Laravel 422 response.
  static String _validationMessage(Object? data) {
    if (data is Map<String, dynamic>) {
      final errors = data['errors'];
      if (errors is Map<String, dynamic> && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) {
          return first.first.toString();
        }
      }
      final message = data['message'];
      if (message is String && message.isNotEmpty) {
        return message;
      }
    }
    return 'The device details are invalid.';
  }

  /// Returns the devices owned by the account that [token] belongs to.
  Future<List<FamilyDevice>> listDevices({required String token}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/devices',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final body = response.data ?? const <String, dynamic>{};
      final items = body['data'];
      if (items is! List) {
        throw const DeviceApiException('Unexpected response from the server.');
      }
      return items
          .map((item) => FamilyDevice.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        throw const DeviceApiException(
          'Your session has expired. Please sign in again.',
          unauthorized: true,
        );
      }
      throw const DeviceApiException(
        'Could not load devices. Check your connection and try again.',
      );
    }
  }
}
