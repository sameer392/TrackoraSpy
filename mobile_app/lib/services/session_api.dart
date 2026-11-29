import 'package:dio/dio.dart';

import '../models/api_exception.dart';
import '../models/camera_session.dart';

/// Calls the camera session endpoints of the backend API.
class SessionApi {
  SessionApi(this._dio);

  final Dio _dio;

  Options _auth(String token) =>
      Options(headers: {'Authorization': 'Bearer $token'});

  /// Sessions the account requested, plus sessions for devices it owns.
  Future<List<CameraSession>> listSessions({required String token}) async {
    final body = await _send(
      () => _dio.get<Map<String, dynamic>>('/sessions', options: _auth(token)),
    );
    final items = body['data'];
    if (items is! List) {
      throw const ApiException('Unexpected response from the server.');
    }
    return items
        .map((item) => CameraSession.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  /// Asks to view the device with the given shareable [deviceCode]
  /// (for example DEV-7KQ2M9XB).
  Future<void> requestSession({
    required String token,
    required String deviceCode,
  }) async {
    await _send(
      () => _dio.post<Map<String, dynamic>>(
        '/sessions',
        data: {'device_code': deviceCode},
        options: _auth(token),
      ),
    );
  }

  /// Device owner: allow a requested session.
  Future<void> acceptSession({required String token, required int id}) =>
      _post(token, id, 'accept');

  /// Device owner: refuse a requested session.
  Future<void> denySession({required String token, required int id}) =>
      _post(token, id, 'deny');

  /// Device owner or requester: stop an active session.
  Future<void> endSession({required String token, required int id}) =>
      _post(token, id, 'end');

  /// Requester: withdraw a request that has not been answered yet.
  Future<void> cancelSession({required String token, required int id}) async {
    await _send(
      () => _dio.delete<Map<String, dynamic>>(
        '/sessions/$id',
        options: _auth(token),
      ),
    );
  }

  /// One session by id. Used by the live view to notice when it has ended.
  Future<CameraSession> getSession({required String token, required int id}) async {
    final body = await _send(
      () => _dio.get<Map<String, dynamic>>('/sessions/$id', options: _auth(token)),
    );
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Unexpected response from the server.');
    }
    return CameraSession.fromJson(data);
  }

  Future<void> _post(String token, int id, String action) async {
    await _send(
      () => _dio.post<Map<String, dynamic>>(
        '/sessions/$id/$action',
        options: _auth(token),
      ),
    );
  }

  Future<Map<String, dynamic>> _send(
    Future<Response<Map<String, dynamic>>> Function() call,
  ) async {
    try {
      final response = await call();
      return response.data ?? const <String, dynamic>{};
    } on DioException catch (error) {
      throw _toException(error);
    }
  }

  ApiException _toException(DioException error) {
    final response = error.response;
    switch (response?.statusCode) {
      case 401:
        return const ApiException(
          'Your session has expired. Please sign in again.',
          unauthorized: true,
        );
      case 403:
        return const ApiException('You are not allowed to do that.');
      case 404:
        return const ApiException('That device or session no longer exists.');
      case 400:
      case 409:
        final data = response?.data;
        final message = data is Map<String, dynamic> ? data['message'] : null;
        return ApiException(
          message is String && message.isNotEmpty
              ? message
              : 'That action is not available right now.',
        );
      case 422:
        return ApiException(_validationMessage(response?.data));
      default:
        return const ApiException(
          'Could not reach the server. Check your connection and try again.',
        );
    }
  }

  static String _validationMessage(Object? data) {
    if (data is Map<String, dynamic>) {
      final errors = data['errors'];
      if (errors is Map<String, dynamic> && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) {
          return first.first.toString();
        }
      }
    }
    return 'Check the details and try again.';
  }
}
