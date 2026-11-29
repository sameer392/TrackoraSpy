import 'package:dio/dio.dart';
import 'package:mobile_app/models/family_device.dart';
import 'package:mobile_app/models/login_result.dart';
import 'package:mobile_app/services/auth_api.dart';
import 'package:mobile_app/services/device_api.dart';
import 'package:mobile_app/services/device_registration_api.dart';
import 'package:mobile_app/services/pairing_api.dart';
import 'package:mobile_app/services/token_storage.dart';

/// Returns a canned login result or throws the configured exception.
class FakeAuthApi extends AuthApi {
  FakeAuthApi({this.result, this.error}) : super(Dio());

  final LoginResult? result;
  final Object? error;

  /// Answers the startup session check for a saved account token.
  @override
  Future<AuthUser> currentUser({required String token}) async {
    return const AuthUser(name: 'Asha', email: 't@example.com');
  }

  @override
  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    if (error != null) {
      throw error!;
    }
    return result!;
  }
}

/// Keeps both tokens in memory instead of the platform keystore.
class FakeTokenStorage extends TokenStorage {
  String? saved;
  String? savedDeviceToken;

  @override
  Future<String?> readToken() async => saved;

  @override
  Future<void> saveToken(String token) async {
    saved = token;
  }

  @override
  Future<void> deleteToken() async {
    saved = null;
  }

  @override
  Future<String?> readDeviceToken() async => savedDeviceToken;

  @override
  Future<void> saveDeviceToken(String token) async {
    savedDeviceToken = token;
  }

  @override
  Future<void> deleteDeviceToken() async {
    savedDeviceToken = null;
  }
}

/// Returns a canned device list, or throws [error] when set.
class FakeDeviceApi extends DeviceApi {
  FakeDeviceApi({List<FamilyDevice> devices = const [], this.error})
      : devices = List.of(devices),
        super(Dio());

  final List<FamilyDevice> devices;
  final Object? error;

  @override
  Future<List<FamilyDevice>> listDevices({required String token}) async {
    if (error != null) {
      throw error!;
    }
    return List.of(devices);
  }

  /// Set [revokeError] to make deletes fail.
  Object? revokeError;

  @override
  Future<void> revokeDevice({required String token, required int id}) async {
    if (revokeError != null) {
      throw revokeError!;
    }
    devices.removeWhere((device) => device.id == id);
  }
}

/// Returns a canned pairing code, or throws [error] when set.
class FakePairingApi extends PairingApi {
  FakePairingApi({this.code = '7KQ2-M9XB', this.error}) : super(Dio());

  final String code;
  final Object? error;
  int created = 0;

  @override
  Future<PairingCode> createCode({required String token}) async {
    created++;
    if (error != null) {
      throw error!;
    }
    return PairingCode(
      code: code,
      expiresAt: DateTime(2026, 11, 29, 9, 30),
    );
  }
}

/// Records registrations and heartbeats. Set [registerError] or
/// [heartbeatError] to make those calls fail.
class FakeDeviceRegistrationApi extends DeviceRegistrationApi {
  FakeDeviceRegistrationApi({this.registerError, this.heartbeatError})
      : super(Dio());

  final Object? registerError;
  final Object? heartbeatError;
  final List<String> registeredCodes = [];
  final List<String> heartbeatTokens = [];

  @override
  Future<DeviceRegistration> register({
    required String pairingCode,
    required String deviceName,
  }) async {
    if (registerError != null) {
      throw registerError!;
    }
    registeredCodes.add(pairingCode);
    return DeviceRegistration(
      token: 'device-token-1',
      deviceName: deviceName,
      deviceId: 'DEV-FAKE0001',
    );
  }

  @override
  Future<void> heartbeat({required String token}) async {
    heartbeatTokens.add(token);
    if (heartbeatError != null) {
      throw heartbeatError!;
    }
  }
}
