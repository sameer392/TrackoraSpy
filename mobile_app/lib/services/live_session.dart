import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// One side of a live-view connection. The monitored phone runs the camera
/// side; the viewer runs the other.
abstract class LiveSession {
  /// Connects. Throws [LiveSessionException] with a user-facing message if
  /// the connection cannot be set up (for example, camera permission denied).
  Future<void> start();

  /// Disconnects and releases the camera or video surface.
  Future<void> stop();

  /// True once media is flowing between the two phones.
  ValueListenable<bool> get connected;

  /// The video surface, used by the viewer. Null on the camera side.
  RTCVideoRenderer? get renderer;
}

class LiveSessionException implements Exception {
  const LiveSessionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// STUN servers used to discover addresses. Both phones are on the same
/// network during testing, so no relay (TURN) server is configured yet.
const rtcConfiguration = <String, dynamic>{
  'iceServers': [
    {'urls': 'stun:stun.l.google.com:19302'},
  ],
};
