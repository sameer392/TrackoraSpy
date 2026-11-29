import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:mobile_app/models/family_device.dart';
import 'package:mobile_app/models/login_result.dart';
import 'package:mobile_app/services/auth_api.dart';
import 'package:mobile_app/services/device_api.dart';
import 'package:mobile_app/services/device_registration_api.dart';
import 'package:mobile_app/providers/monitor_providers.dart';
import 'package:mobile_app/services/live_session.dart';
import 'package:mobile_app/services/pairing_api.dart';
import 'package:mobile_app/services/signal_api.dart';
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

  final List<String> unregisteredTokens = [];

  @override
  Future<void> unregister({required String token}) async {
    unregisteredTokens.add(token);
  }
}

/// Signaling API with a settable list of active sessions. Sent messages are
/// recorded and nothing is relayed.
class FakeSignalApi extends SignalApi {
  FakeSignalApi({List<int> activeIds = const []})
      : activeIds = List.of(activeIds),
        super(Dio());

  final List<int> activeIds;
  final List<String> sent = [];

  @override
  Future<List<int>> activeSessionIds({required String deviceToken}) async {
    return List.of(activeIds);
  }

  @override
  Future<int> send({
    required String token,
    required int sessionId,
    required String type,
    required String payload,
  }) async {
    sent.add('$sessionId:$type');
    return sent.length;
  }

  @override
  Future<List<SignalMessage>> fetch({
    required String token,
    required int sessionId,
    required int after,
  }) async {
    return const [];
  }
}

/// Live session that does not touch the camera or the network. It records
/// start and stop, and can be told to fail to start.
class FakeLiveSession implements LiveSession {
  FakeLiveSession(this.sessionId, {this.startError});

  final int sessionId;
  final LiveSessionException? startError;
  bool started = false;
  bool stopped = false;

  @override
  Future<void> start() async {
    if (startError != null) {
      throw startError!;
    }
    started = true;
  }

  @override
  Future<void> stop() async {
    stopped = true;
  }

  @override
  ValueListenable<bool> get connected => ValueNotifier(false);

  @override
  RTCVideoRenderer? get renderer => null;
}

/// Monitor control that does nothing, so tests never start the real service.
class FakeMonitorControl implements MonitorControl {
  int starts = 0;
  int stops = 0;

  @override
  Future<void> start() async {
    starts++;
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}
