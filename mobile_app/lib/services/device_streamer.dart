import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';

import 'live_session.dart';
import 'signal_api.dart';

/// Camera side of a live view, run on the monitored phone.
///
/// It sends an offer when it starts, and a fresh offer each time a viewer
/// sends 'hello', so every viewer gets a clean connection. Answers and
/// candidates are only applied when they belong to the current offer.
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
  bool _polling = false;
  int _lastId = 0;

  /// Message id of the current offer. Answers and candidates must carry it.
  int? _attempt;
  bool _remoteSet = false;
  final List<RTCIceCandidate> _pendingRemote = [];
  final List<Map<String, dynamic>> _queuedLocal = [];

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

    // Ignore anything already on the session; only newer messages matter.
    final existing = await api.fetch(token: deviceToken, sessionId: sessionId, after: 0);
    for (final message in existing) {
      _lastId = message.id > _lastId ? message.id : _lastId;
    }

    await _offer();
    _poll = Timer.periodic(pollInterval, (_) => _pull());
  }

  /// Starts a new connection and offers it to the viewer.
  Future<void> _offer() async {
    await _connection?.close();
    _attempt = null;
    _remoteSet = false;
    _pendingRemote.clear();
    _queuedLocal.clear();

    final connection = await createPeerConnection(
      await api.iceConfiguration(token: deviceToken),
    );
    _connection = connection;
    for (final track in _stream?.getVideoTracks() ?? const <MediaStreamTrack>[]) {
      await connection.addTrack(track, _stream!);
    }

    connection.onIceCandidate = (candidate) {
      if (candidate.candidate == null) {
        return;
      }
      final message = {
        'candidate': candidate.candidate,
        'sdpMid': candidate.sdpMid,
        'sdpMLineIndex': candidate.sdpMLineIndex,
      };
      final attempt = _attempt;
      if (attempt == null) {
        _queuedLocal.add(message);
      } else {
        _sendCandidate(message, attempt);
      }
    };
    connection.onConnectionState = (state) {
      _connected.value = state == RTCPeerConnectionState.RTCPeerConnectionStateConnected;
    };

    final offer = await connection.createOffer({});
    await connection.setLocalDescription(offer);
    final id = await api.send(
      token: deviceToken,
      sessionId: sessionId,
      type: 'offer',
      payload: jsonEncode({'sdp': offer.sdp, 'type': offer.type}),
    );
    _attempt = id;
    for (final message in List.of(_queuedLocal)) {
      _sendCandidate(message, id);
    }
    _queuedLocal.clear();
  }

  void _sendCandidate(Map<String, dynamic> candidate, int attempt) {
    api
        .send(
          token: deviceToken,
          sessionId: sessionId,
          type: 'candidate',
          payload: jsonEncode({...candidate, 'attempt': attempt}),
        )
        .catchError((_) => 0);
  }

  /// Reads new viewer messages. Errors are retried on the next tick.
  Future<void> _pull() async {
    if (_polling) {
      return; // the previous read is still running
    }
    _polling = true;
    try {
      final messages = await api.fetch(
        token: deviceToken,
        sessionId: sessionId,
        after: _lastId,
      );
      for (final message in messages) {
        _lastId = message.id > _lastId ? message.id : _lastId;
        if (message.type == 'hello') {
          await _offer();
        } else if (message.type == 'answer') {
          await _applyAnswer(message);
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

  Future<void> _applyAnswer(SignalMessage message) async {
    final data = jsonDecode(message.payload) as Map<String, dynamic>;
    if (data['attempt'] != _attempt || _remoteSet) {
      return; // an answer for an older offer
    }
    final connection = _connection;
    if (connection == null) {
      return;
    }
    await connection.setRemoteDescription(
      RTCSessionDescription(data['sdp'] as String, data['type'] as String),
    );
    _remoteSet = true;
    for (final candidate in _pendingRemote) {
      await connection.addCandidate(candidate);
    }
    _pendingRemote.clear();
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
      _pendingRemote.add(candidate);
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
