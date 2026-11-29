import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'live_session.dart';
import 'signal_api.dart';

/// Viewer side of a live view. It waits for the camera's offer, answers it,
/// and shows the incoming video.
class LiveViewer implements LiveSession {
  LiveViewer({
    required this.api,
    required this.accountToken,
    required this.sessionId,
    this.pollInterval = const Duration(seconds: 1),
  });

  final SignalApi api;
  final String accountToken;
  final int sessionId;
  final Duration pollInterval;

  final ValueNotifier<bool> _connected = ValueNotifier(false);
  final RTCVideoRenderer _renderer = RTCVideoRenderer();
  RTCPeerConnection? _connection;
  Timer? _poll;
  int _lastId = 0;
  bool _remoteSet = false;
  bool _polling = false;
  final List<RTCIceCandidate> _pending = [];

  @override
  ValueListenable<bool> get connected => _connected;

  @override
  RTCVideoRenderer get renderer => _renderer;

  @override
  Future<void> start() async {
    await _renderer.initialize();
    final connection = await createPeerConnection(rtcConfiguration);
    _connection = connection;

    connection.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        _renderer.srcObject = event.streams.first;
      }
    };
    connection.onIceCandidate = (candidate) {
      if (candidate.candidate == null) {
        return;
      }
      api
          .send(
            token: accountToken,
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

    _poll = Timer.periodic(pollInterval, (_) => _pullOffer());
  }

  /// Reads the camera's offer and candidates, answers once, and applies the
  /// candidates. Errors are retried on the next tick.
  Future<void> _pullOffer() async {
    if (_polling) return; // a previous poll is still running
    _polling = true;
    try {
      await _readOffer();
    } finally {
      _polling = false;
    }
  }

  Future<void> _readOffer() async {
    try {
      final messages = await api.fetch(
        token: accountToken,
        sessionId: sessionId,
        after: _lastId,
      );
      for (final message in messages) {
        _lastId = message.id > _lastId ? message.id : _lastId;
        final connection = _connection;
        if (connection == null) {
          continue;
        }
        if (message.type == 'offer' && !_remoteSet) {
          final data = jsonDecode(message.payload) as Map<String, dynamic>;
          await connection.setRemoteDescription(
            RTCSessionDescription(data['sdp'] as String, data['type'] as String),
          );
          _remoteSet = true;
          final answer = await connection.createAnswer({});
          await connection.setLocalDescription(answer);
          await api.send(
            token: accountToken,
            sessionId: sessionId,
            type: 'answer',
            payload: jsonEncode({'sdp': answer.sdp, 'type': answer.type}),
          );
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
    _renderer.srcObject = null;
    await _renderer.dispose();
  }
}
