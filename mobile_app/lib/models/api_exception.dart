/// An error from the backend that can be shown to the user.
class ApiException implements Exception {
  const ApiException(this.message, {this.unauthorized = false});

  /// Text that is safe to show directly in the UI.
  final String message;

  /// True when the saved token was rejected (HTTP 401).
  final bool unauthorized;

  @override
  String toString() => message;
}
