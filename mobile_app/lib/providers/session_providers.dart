import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/api_exception.dart';
import '../models/camera_session.dart';
import '../services/session_api.dart';
import 'auth_providers.dart';
import 'device_providers.dart';

final sessionApiProvider = Provider<SessionApi>((ref) {
  return SessionApi(ref.watch(dioProvider));
});

/// Sessions grouped by what the signed-in user can do with them.
class SessionsView {
  const SessionsView({
    required this.incoming,
    required this.outgoing,
    required this.active,
    this.viewable = const [],
  });

  /// Requests for devices the user owns. The user can accept or deny them.
  final List<CameraSession> incoming;

  /// Requests the user made that are still waiting for an answer.
  final List<CameraSession> outgoing;

  /// Sessions that are running now. Either side can end them.
  final List<CameraSession> active;

  /// Active sessions this account requested, so it can watch the camera.
  final List<CameraSession> viewable;

  bool get isEmpty => incoming.isEmpty && outgoing.isEmpty && active.isEmpty;
}

/// Loads sessions and performs request, accept, deny, end, and cancel.
///
/// The API does not say who owns a device, so ownership comes from the
/// user's own device list: a requested session for one of those devices is
/// incoming; any other requested session is one the user made.
class SessionsController extends AsyncNotifier<SessionsView> {
  @override
  Future<SessionsView> build() => _load();

  Future<String> _requireToken() async {
    final token = await ref.read(tokenStorageProvider).readToken();
    if (token == null) {
      throw const ApiException(
        'Your session has expired. Please sign in again.',
        unauthorized: true,
      );
    }
    return token;
  }

  Future<SessionsView> _load() async {
    final token = await _requireToken();
    final devices = await ref.read(deviceApiProvider).listDevices(token: token);
    final ownedDeviceIds = devices.map((device) => device.id).toSet();
    final me = ref.read(authControllerProvider).userId;
    final sessions =
        await ref.read(sessionApiProvider).listSessions(token: token);

    final incoming = <CameraSession>[];
    final outgoing = <CameraSession>[];
    final active = <CameraSession>[];
    final viewable = <CameraSession>[];
    for (final session in sessions) {
      if (session.status == 'active') {
        active.add(session);
        if (me != null && session.requestedByUserId == me) {
          viewable.add(session);
        }
      } else if (session.status == 'requested') {
        if (ownedDeviceIds.contains(session.deviceId)) {
          incoming.add(session);
        } else {
          outgoing.add(session);
        }
      }
    }
    return SessionsView(
      incoming: incoming,
      outgoing: outgoing,
      active: active,
      viewable: viewable,
    );
  }

  /// Reloads the sessions. The previous view stays visible while loading.
  Future<void> refresh() async {
    state = await AsyncValue.guard(_load);
  }

  Future<void> _perform(
    Future<void> Function(SessionApi api, String token) action,
  ) async {
    final token = await _requireToken();
    await action(ref.read(sessionApiProvider), token);
    await refresh();
  }

  Future<void> request(String deviceCode) => _perform(
        (api, token) => api.requestSession(token: token, deviceCode: deviceCode),
      );

  Future<void> accept(int id) => _perform(
        (api, token) => api.acceptSession(token: token, id: id),
      );

  Future<void> deny(int id) => _perform(
        (api, token) => api.denySession(token: token, id: id),
      );

  Future<void> end(int id) => _perform(
        (api, token) => api.endSession(token: token, id: id),
      );

  Future<void> cancel(int id) => _perform(
        (api, token) => api.cancelSession(token: token, id: id),
      );
}

final sessionsControllerProvider =
    AsyncNotifierProvider<SessionsController, SessionsView>(
  SessionsController.new,
);
