import 'api_exception.dart';

/// A device enrolled under the signed-in account (GET /api/devices).
class FamilyDevice {
  const FamilyDevice({
    required this.id,
    required this.deviceName,
    required this.deviceId,
    required this.status,
    this.lastSeenAt,
  });

  factory FamilyDevice.fromJson(Map<String, dynamic> json) {
    final lastSeen = json['last_seen_at'];
    return FamilyDevice(
      id: json['id'] as int,
      deviceName: json['device_name'] as String,
      deviceId: json['device_id'] as String,
      status: json['status'] as String? ?? 'unknown',
      lastSeenAt: lastSeen is String ? DateTime.tryParse(lastSeen) : null,
    );
  }

  final int id;
  final String deviceName;

  /// Identifier reported by the device itself (not the database id).
  final String deviceId;

  /// One of: active, inactive, pending.
  final String status;

  final DateTime? lastSeenAt;
}


/// Thrown when a device request fails. It is an [ApiException], so screens
/// can handle it the same way as other API errors.
class DeviceApiException extends ApiException {
  const DeviceApiException(super.message, {super.unauthorized});
}
