/// Result of a successful login against POST /api/login.
class LoginResult {
  const LoginResult({
    required this.token,
    required this.userName,
    this.userEmail = '',
    this.userId,
  });

  /// Sanctum bearer token to send on authenticated requests.
  final String token;

  /// Display name of the signed-in user.
  final String userName;

  /// Email address of the signed-in user.
  final String userEmail;

  /// Database id of the signed-in user.
  final int? userId;
}

/// The signed-in user, as returned by GET /api/user.
class AuthUser {
  const AuthUser({required this.name, required this.email, this.id});

  final String name;
  final String email;

  final int? id;
}

/// The backend rejected the email or password (HTTP 401).
class InvalidCredentialsException implements Exception {
  const InvalidCredentialsException();
}

/// A saved token was rejected by the backend (HTTP 401), so the user must
/// sign in again.
class SessionExpiredException implements Exception {
  const SessionExpiredException();
}

/// The backend could not be reached or returned an unexpected response.
class AuthNetworkException implements Exception {
  const AuthNetworkException([this.details]);

  final String? details;
}
