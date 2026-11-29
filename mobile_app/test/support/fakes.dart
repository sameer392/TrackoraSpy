import 'package:dio/dio.dart';
import 'package:mobile_app/models/family_device.dart';
import 'package:mobile_app/models/login_result.dart';
import 'package:mobile_app/services/auth_api.dart';
import 'package:mobile_app/services/device_api.dart';
import 'package:mobile_app/services/token_storage.dart';

/// Returns a canned login result or throws the configured exception.
class FakeAuthApi extends AuthApi {
  FakeAuthApi({this.result, this.error}) : super(Dio());

  final LoginResult? result;
  final Object? error;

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

/// Keeps the token in memory instead of the platform keystore.
class FakeTokenStorage extends TokenStorage {
  String? saved;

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
}

/// Returns a canned device list, or throws [error] when set.
class FakeDeviceApi extends DeviceApi {
  FakeDeviceApi({this.devices = const [], this.error}) : super(Dio());

  final List<FamilyDevice> devices;
  final Object? error;

  @override
  Future<List<FamilyDevice>> listDevices({required String token}) async {
    if (error != null) {
      throw error!;
    }
    return devices;
  }
}
