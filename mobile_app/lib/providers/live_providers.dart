import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/device_streamer.dart';
import '../services/live_session.dart';
import '../services/live_viewer.dart';
import '../services/signal_api.dart';
import 'auth_providers.dart';

final signalApiProvider = Provider<SignalApi>((ref) {
  return SignalApi(ref.watch(dioProvider));
});

/// Builds the camera side for a session. Arguments: device token, session id.
final liveStreamerFactoryProvider = Provider<LiveSession Function(String, int)>((ref) {
  final api = ref.watch(signalApiProvider);
  return (deviceToken, sessionId) => DeviceStreamer(
        api: api,
        deviceToken: deviceToken,
        sessionId: sessionId,
      );
});

/// Builds the viewer side for a session. Arguments: account token, session id.
final liveViewerFactoryProvider = Provider<LiveSession Function(String, int)>((ref) {
  final api = ref.watch(signalApiProvider);
  return (accountToken, sessionId) => LiveViewer(
        api: api,
        accountToken: accountToken,
        sessionId: sessionId,
      );
});

/// Keeps one camera stream running per active session on this phone, and
/// stops streams whose session has ended.
class StreamSupervisor {
  StreamSupervisor(this._create);

  final LiveSession Function(int sessionId) _create;
  final Map<int, LiveSession> _running = {};
  final Set<int> _failed = {};

  /// Set when a stream could not start, for example without camera permission.
  String? lastError;

  int get runningCount => _running.length;

  /// Brings the running streams in line with [activeIds].
  Future<void> sync(Set<int> activeIds) async {
    for (final id in _running.keys.toList()) {
      if (!activeIds.contains(id)) {
        final session = _running.remove(id);
        await session?.stop();
      }
    }
    _failed.removeWhere((id) => !activeIds.contains(id));

    for (final id in activeIds) {
      if (_running.containsKey(id) || _failed.contains(id)) {
        continue;
      }
      final session = _create(id);
      try {
        await session.start();
        _running[id] = session;
        lastError = null;
      } catch (error) {
        // Any failure to start is reported, never silently dropped.
        lastError = error is LiveSessionException
            ? error.message
            : 'Could not start the camera: $error';
        _failed.add(id);
        await session.stop();
      }
    }
  }

  Future<void> stopAll() async {
    for (final session in _running.values) {
      await session.stop();
    }
    _running.clear();
    _failed.clear();
  }
}
