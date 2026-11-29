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

/// In-memory device API. Enrolled devices are added to [devices]. Set
/// [error] to fail loads, or [enrollError] to fail enrolls.
class FakeDeviceApi extends DeviceApi {
  FakeDeviceApi({
    List<FamilyDevice> devices = const [],
    this.error,
    this.enrollError,
  })  : devices = List.of(devices),
        super(Dio());

  final List<FamilyDevice> devices;
  final Object? error;
  final Object? enrollError;

  @override
  Future<List<FamilyDevice>> listDevices({required String token}) async {
    if (error != null) {
      throw error!;
    }
    return List.of(devices);
  }

  @override
  Future<FamilyDevice> enrollDevice({
    required String token,
    required String deviceName,
    required String deviceId,
    required String status,
  }) async {
    if (enrollError != null) {
      throw enrollError!;
    }
    final device = FamilyDevice(
      id: devices.length + 1,
      deviceName: deviceName,
      deviceId: deviceId,
      status: status,
    );
    devices.add(device);
    return device;
  }
}
