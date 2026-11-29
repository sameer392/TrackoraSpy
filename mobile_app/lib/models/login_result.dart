/// Result of a successful login against POST /api/login.
class LoginResult {
  const LoginResult({required this.token, required this.userName});

  /// Sanctum bearer token to send on authenticated requests.
  final String token;

  /// Display name of the signed-in user.
  final String userName;
}

/// The backend rejected the email or password (HTTP 401).
class InvalidCredentialsException implements Exception {
  const InvalidCredentialsException();
}

/// The backend could not be reached or returned an unexpected response.
class AuthNetworkException implements Exception {
  const AuthNetworkException([this.details]);

  final String? details;
}
