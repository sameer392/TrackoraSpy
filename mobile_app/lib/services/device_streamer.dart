import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';

import 'live_session.dart';
import 'signal_api.dart';

/// Camera side of a live view, run on the monitored phone. It captures the
/// camera, sends an offer through the server, and applies the viewer's
/// answer and network candidates.
class DeviceStreamer implements LiveSession {
  DeviceStreamer({
    required this.api,
    required this.deviceToken,
    required this.sessionId,
    this.pollInterval = const Duration(seconds: 1),
  });

  final SignalApi api;
  final String deviceToken;
  final int sessionId;
  final Duration pollInterval;

  final ValueNotifier<bool> _connected = ValueNotifier(false);
  MediaStream? _stream;
  RTCPeerConnection? _connection;
  Timer? _poll;
  int _lastId = 0;
  bool _remoteSet = false;
  bool _polling = false;
  final List<RTCIceCandidate> _pending = [];

  @override
  ValueListenable<bool> get connected => _connected;

  @override
  RTCVideoRenderer? get renderer => null;

  @override
  Future<void> start() async {
    try {
      await _start();
    } on LiveSessionException {
      await stop();
      rethrow;
    } catch (error) {
      await stop();
      throw LiveSessionException('Could not start the camera: $error');
    }
  }

  Future<void> _start() async {
    final permission = await Permission.camera.request();
    if (!permission.isGranted) {
      throw const LiveSessionException(
        'Camera permission is needed to share the live view.',
      );
    }

    _stream = await navigator.mediaDevices.getUserMedia({
      'audio': false,
      'video': {'facingMode': 'environment'},
    });
    final connection = await createPeerConnection(rtcConfiguration);
    _connection = connection;

    for (final track in _stream!.getVideoTracks()) {
      await connection.addTrack(track, _stream!);
    }

    connection.onIceCandidate = (candidate) {
      if (candidate.candidate == null) {
        return;
      }
      api
          .send(
            token: deviceToken,
            sessionId: sessionId,
            type: 'candidate',
            payload: jsonEncode({
              'candidate': candidate.candidate,
              'sdpMid': candidate.sdpMid,
              'sdpMLineIndex': candidate.sdpMLineIndex,
            }),
          )
          .catchError((_) {});
    };
    connection.onConnectionState = (state) {
      _connected.value = state == RTCPeerConnectionState.RTCPeerConnectionStateConnected;
    };

    final offer = await connection.createOffer({});
    await connection.setLocalDescription(offer);
    await api.send(
      token: deviceToken,
      sessionId: sessionId,
      type: 'offer',
      payload: jsonEncode({'sdp': offer.sdp, 'type': offer.type}),
    );

    _poll = Timer.periodic(pollInterval, (_) => _pullAnswers());
  }

  /// Reads the viewer's answer and candidates. Errors are retried on the
  /// next tick.
  Future<void> _pullAnswers() async {
    if (_polling) return; // a previous poll is still running
    _polling = true;
    try {
      await _readAnswers();
    } finally {
      _polling = false;
    }
  }

  Future<void> _readAnswers() async {
    try {
      final messages = await api.fetch(
        token: deviceToken,
        sessionId: sessionId,
        after: _lastId,
      );
      for (final message in messages) {
        _lastId = message.id > _lastId ? message.id : _lastId;
        final connection = _connection;
        if (connection == null) {
          continue;
        }
        if (message.type == 'answer' && !_remoteSet) {
          final data = jsonDecode(message.payload) as Map<String, dynamic>;
          await connection.setRemoteDescription(
            RTCSessionDescription(data['sdp'] as String, data['type'] as String),
          );
          _remoteSet = true;
          for (final candidate in _pending) {
            await connection.addCandidate(candidate);
          }
          _pending.clear();
        } else if (message.type == 'candidate') {
          final data = jsonDecode(message.payload) as Map<String, dynamic>;
          final candidate = RTCIceCandidate(
            data['candidate'] as String?,
            data['sdpMid'] as String?,
            data['sdpMLineIndex'] as int?,
          );
          if (_remoteSet) {
            await connection.addCandidate(candidate);
          } else {
            _pending.add(candidate);
          }
        }
      }
    } catch (_) {
      // Try again on the next tick.
    }
  }

  @override
  Future<void> stop() async {
    _poll?.cancel();
    _poll = null;
    _connected.value = false;
    await _connection?.close();
    _connection = null;
    for (final track in _stream?.getTracks() ?? const <MediaStreamTrack>[]) {
      await track.stop();
    }
    await _stream?.dispose();
    _stream = null;
  }
}
