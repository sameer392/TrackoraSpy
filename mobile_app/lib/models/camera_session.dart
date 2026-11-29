/// A camera session request or session (GET /api/sessions).
///
/// Status moves through: requested -> active -> ended, or requested -> denied,
/// or requested -> ended when the requester cancels.
class CameraSession {
  const CameraSession({
    required this.id,
    required this.deviceId,
    required this.requestedByUserId,
    required this.status,
    this.startedAt,
    this.endedAt,
  });

  factory CameraSession.fromJson(Map<String, dynamic> json) {
    DateTime? parse(Object? value) =>
        value is String ? DateTime.tryParse(value) : null;

    return CameraSession(
      id: json['id'] as int,
      deviceId: json['device_id'] as int,
      requestedByUserId: json['requested_by_user_id'] as int,
      status: json['status'] as String,
      startedAt: parse(json['started_at']),
      endedAt: parse(json['ended_at']),
    );
  }

  final int id;

  /// Numeric id of the device the session is for (the device's database id).
  final int deviceId;

  final int requestedByUserId;

  final String status;
  final DateTime? startedAt;
  final DateTime? endedAt;
}
