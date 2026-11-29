import 'package:dio/dio.dart';

import '../models/api_exception.dart';

/// A one-time code that a monitored device can use to register itself.
class PairingCode {
  const PairingCode({required this.code, required this.expiresAt});

  /// Display form, e.g. 7KQ2-M9XB.
  final String code;

  final DateTime expiresAt;
}

/// Calls the owner-side pairing endpoint.
class PairingApi {
  PairingApi(this._dio);

  final Dio _dio;

  /// Creates a new code for the account that [token] belongs to.
  Future<PairingCode> createCode({required String token}) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/pairing-codes',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final data = response.data?['data'];
      if (data is! Map<String, dynamic>) {
        throw const ApiException('Unexpected response from the server.');
      }
      final expires = DateTime.tryParse(data['expires_at'] as String? ?? '');
      return PairingCode(
        code: data['code'] as String,
        expiresAt: (expires ?? DateTime.now().add(const Duration(minutes: 10))).toLocal(),
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        throw const ApiException(
          'Your session has expired. Please sign in again.',
          unauthorized: true,
        );
      }
      throw const ApiException(
        'Could not create a code. Check your connection and try again.',
      );
    }
  }
}
