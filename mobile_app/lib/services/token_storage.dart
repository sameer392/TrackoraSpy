import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps API tokens in the platform's secure storage
/// (Keystore on Android, Keychain on iOS).
///
/// Two tokens are kept separately: the account token, used when the phone is
/// an owner's or requester's app, and the device token, used when the phone
/// is registered as a monitored device.
class TokenStorage {
  TokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'auth_token';
  static const _deviceTokenKey = 'device_token';

  final FlutterSecureStorage _storage;

  Future<String?> readToken() => _storage.read(key: _tokenKey);

  Future<void> saveToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  Future<void> deleteToken() => _storage.delete(key: _tokenKey);

  Future<String?> readDeviceToken() => _storage.read(key: _deviceTokenKey);

  Future<void> saveDeviceToken(String token) =>
      _storage.write(key: _deviceTokenKey, value: token);

  Future<void> deleteDeviceToken() => _storage.delete(key: _deviceTokenKey);
}
