import 'package:dio/dio.dart';

import '../models/login_result.dart';

/// Calls the authentication endpoints of the backend API.
class AuthApi {
  AuthApi(this._dio);

  final Dio _dio;

  /// Returns the display name for [token], or throws
  /// [SessionExpiredException] if the server no longer accepts it.
  Future<AuthUser> currentUser({required String token}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/user',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final user = response.data?['user'];
      final map = user is Map<String, dynamic> ? user : const <String, dynamic>{};
      return AuthUser(
        name: map['name'] as String? ?? '',
        email: map['email'] as String? ?? '',
        id: map['id'] as int?,
      );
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
      final map = user is Map<String, dynamic> ? user : const <String, dynamic>{};
      return LoginResult(
        token: token,
        userName: map['name'] as String? ?? email,
        userEmail: map['email'] as String? ?? email,
        userId: map['id'] as int?,
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        throw const InvalidCredentialsException();
      }
      throw AuthNetworkException(error.message);
    }
  }
}
