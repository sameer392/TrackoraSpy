import 'package:dio/dio.dart';

import '../models/api_exception.dart';
import 'live_session.dart';

/// One signaling message relayed by the server.
class SignalMessage {
  const SignalMessage({required this.id, required this.type, required this.payload});

  factory SignalMessage.fromJson(Map<String, dynamic> json) {
    return SignalMessage(
      id: json['id'] as int,
      type: json['type'] as String,
      payload: json['payload'] as String,
    );
  }

  final int id;

  /// One of: offer, answer, candidate.
  final String type;

  /// JSON text describing the SDP or ICE candidate.
  final String payload;
}

/// Calls the signaling endpoints that carry live-view setup between the
/// monitored device and the viewer.
class SignalApi {
  SignalApi(this._dio);

  final Dio _dio;

  /// Sessions this device should be streaming now. Uses the device token.
  Future<List<int>> activeSessionIds({required String deviceToken}) async {
    final body = await _send(
      () => _dio.get<Map<String, dynamic>>(
        '/devices/active-sessions',
        options: _auth(deviceToken),
      ),
    );
    final items = body['data'];
    if (items is! List) {
      return const [];
    }
    return items
        .map((item) => (item as Map<String, dynamic>)['id'] as int)
        .toList(growable: false);
  }

  /// Sends one message and returns its id on the server. The id is used to
  /// tie answers and candidates to the offer they belong to.
  Future<int> send({
    required String token,
    required int sessionId,
    required String type,
    required String payload,
  }) async {
    final body = await _send(
      () => _dio.post<Map<String, dynamic>>(
        '/sessions/$sessionId/signals',
        data: {'type': type, 'payload': payload},
        options: _auth(token),
      ),
    );
    final data = body['data'];
    return data is Map<String, dynamic> ? (data['id'] as int? ?? 0) : 0;
  }

  /// Messages sent by the other side after message id [after].
  Future<List<SignalMessage>> fetch({
    required String token,
    required int sessionId,
    required int after,
  }) async {
    final body = await _send(
      () => _dio.get<Map<String, dynamic>>(
        '/sessions/$sessionId/signals',
        queryParameters: {'after': after},
        options: _auth(token),
      ),
    );
    final items = body['data'];
    if (items is! List) {
      return const [];
    }
    return items
        .map((item) => SignalMessage.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Options _auth(String token) => Options(headers: {'Authorization': 'Bearer $token'});

  /// ICE servers for a live view: STUN plus the TURN relay with short-lived
  /// credentials. Falls back to public STUN if the server can't be reached.
  Future<Map<String, dynamic>> iceConfiguration({required String token}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/turn-credentials',
        options: _auth(token),
      );
      final data = response.data;
      if (data != null && data['iceServers'] is List) {
        return {'iceServers': data['iceServers']};
      }
    } on Object {
      // Use the default below.
    }
    return rtcConfiguration; // the default constant in live_session.dart
  }

  Future<Map<String, dynamic>> _send(
    Future<Response<Map<String, dynamic>>> Function() call,
  ) async {
    try {
      final response = await call();
      return response.data ?? const <String, dynamic>{};
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401) {
        throw const ApiException(
          'Your session has expired. Please sign in again.',
          unauthorized: true,
        );
      }
      if (status == 400) {
        throw const ApiException('This session is no longer active.');
      }
      if (status == 403) {
        throw const ApiException('You are not part of this session.');
      }
      throw const ApiException('Live view could not reach the server.');
    }
  }
}
