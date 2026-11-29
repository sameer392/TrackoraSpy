import 'package:dio/dio.dart';

import '../models/login_result.dart';

/// Calls the authentication endpoints of the backend API.
class AuthApi {
  AuthApi(this._dio);

  final Dio _dio;

  /// Returns the display name for [token], or throws
  /// [SessionExpiredException] if the server no longer accepts it.
  Future<String> currentUserName({required String token}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/user',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final user = response.data?['user'];
      final name = user is Map<String, dynamic> ? user['name'] as String? : null;
      return name ?? '';
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        throw const SessionExpiredException();
      }
      throw AuthNetworkException(error.message);
    }
  }

  /// Signs in with [email] and [password].
  ///
  /// Throws [InvalidCredentialsException] for HTTP 401 and
  /// [AuthNetworkException] for anything else that goes wrong.
  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/login',
        data: {'email': email, 'password': password},
      );
      final body = response.data ?? const <String, dynamic>{};
      final token = body['token'];
      if (token is! String || token.isEmpty) {
        throw const AuthNetworkException('Login response had no token.');
      }
      final user = body['user'];
      final name = user is Map<String, dynamic> ? user['name'] as String? : null;
      return LoginResult(token: token, userName: name ?? email);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        throw const InvalidCredentialsException();
      }
      throw AuthNetworkException(error.message);
    }
  }
}
