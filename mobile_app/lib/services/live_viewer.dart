import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'live_session.dart';
import 'signal_api.dart';

/// Viewer side of a live view.
///
/// On start it says 'hello' so the camera offers a fresh connection. It then
/// answers each offer with a new connection and applies only the candidates
/// that belong to that offer.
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
  bool _polling = false;
  int _lastId = 0;

  /// Message id of the offer currently being answered.
  int? _attempt;
  bool _remoteSet = false;
  final List<RTCIceCandidate> _pending = [];

  @override
  ValueListenable<bool> get connected => _connected;

  @override
  RTCVideoRenderer get renderer => _renderer;

  @override
  Future<void> start() async {
    await _renderer.initialize();

    // Ignore anything already on the session; the camera will offer again.
    final existing = await api.fetch(token: accountToken, sessionId: sessionId, after: 0);
    for (final message in existing) {
      _lastId = message.id > _lastId ? message.id : _lastId;
    }

    await api.send(
      token: accountToken,
      sessionId: sessionId,
      type: 'hello',
      payload: '{}',
    );
    _poll = Timer.periodic(pollInterval, (_) => _pull());
  }

  /// Reads new camera messages. Errors are retried on the next tick.
  Future<void> _pull() async {
    if (_polling) {
      return; // the previous read is still running
    }
    _polling = true;
    try {
      final messages = await api.fetch(
        token: accountToken,
        sessionId: sessionId,
        after: _lastId,
      );
      for (final message in messages) {
        _lastId = message.id > _lastId ? message.id : _lastId;
        if (message.type == 'offer') {
          await _answer(message);
        } else if (message.type == 'candidate') {
          await _applyCandidate(message);
        }
      }
    } catch (_) {
      // Try again on the next tick.
    } finally {
      _polling = false;
    }
  }

  /// Builds a fresh connection for [offer] and sends the answer.
  Future<void> _answer(SignalMessage offer) async {
    await _connection?.close();
    _attempt = offer.id;
    _remoteSet = false;
    _pending.clear();

    final connection = await createPeerConnection(
      await api.iceConfiguration(token: accountToken),
    );
    _connection = connection;
    connection.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        _renderer.srcObject = event.streams.first;
      }
    };
    connection.onConnectionState = (state) {
      _connected.value = state == RTCPeerConnectionState.RTCPeerConnectionStateConnected;
    };
    final attempt = offer.id;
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
              'attempt': attempt,
            }),
          )
          .catchError((_) => 0);
    };

    final data = jsonDecode(offer.payload) as Map<String, dynamic>;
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
      payload: jsonEncode({'sdp': answer.sdp, 'type': answer.type, 'attempt': offer.id}),
    );
    for (final candidate in _pending) {
      await connection.addCandidate(candidate);
    }
    _pending.clear();
  }

  Future<void> _applyCandidate(SignalMessage message) async {
    final data = jsonDecode(message.payload) as Map<String, dynamic>;
    if (data['attempt'] != _attempt) {
      return; // a candidate for an older offer
    }
    final candidate = RTCIceCandidate(
      data['candidate'] as String?,
      data['sdpMid'] as String?,
      data['sdpMLineIndex'] as int?,
    );
    final connection = _connection;
    if (connection == null) {
      return;
    }
    if (_remoteSet) {
      await connection.addCandidate(candidate);
    } else {
      _pending.add(candidate);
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
