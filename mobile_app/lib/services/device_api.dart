import 'package:dio/dio.dart';

import '../models/family_device.dart';

/// Calls the device endpoints of the backend API.
class DeviceApi {
  DeviceApi(this._dio);

  final Dio _dio;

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

  /// Removes [id] from the account. The monitored phone stops being able to
  /// check in and must be paired again to come back.
  Future<void> revokeDevice({required String token, required int id}) async {
    try {
      await _dio.delete<Map<String, dynamic>>(
        '/devices/$id',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401) {
        throw const DeviceApiException(
          'Your session has expired. Please sign in again.',
          unauthorized: true,
        );
      }
      if (status == 403 || status == 404) {
        throw const DeviceApiException('That device could not be deleted.');
      }
      throw const DeviceApiException(
        'Could not delete the device. Check your connection and try again.',
      );
    }
  }
}
