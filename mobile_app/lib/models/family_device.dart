import 'api_exception.dart';

/// A device enrolled under the signed-in account (GET /api/devices).
class FamilyDevice {
  const FamilyDevice({
    required this.id,
    required this.deviceName,
    required this.deviceId,
    required this.status,
    this.lastSeenAt,
    this.online = false,
  });

  factory FamilyDevice.fromJson(Map<String, dynamic> json) {
    final lastSeen = json['last_seen_at'];
    return FamilyDevice(
      id: json['id'] as int,
      deviceName: json['device_name'] as String,
      deviceId: json['device_id'] as String,
      status: json['status'] as String? ?? 'unknown',
      lastSeenAt: lastSeen is String ? DateTime.tryParse(lastSeen) : null,
      online: json['online'] as bool? ?? false,
    );
  }

  final int id;
  final String deviceName;

  /// Identifier reported by the device itself (not the database id).
  final String deviceId;

  /// One of: active, inactive, pending.
  final String status;

  final DateTime? lastSeenAt;

  /// Decided by the server: checked in within the last two minutes and not
  /// stopped. The app does not compare clocks itself.
  final bool online;

  /// What the owner sees: Inactive, Online, or Offline.
  String get presenceLabel {
    if (status == 'inactive') {
      return 'Inactive';
    }
    return online ? 'Online' : 'Offline';
  }
}

/// Thrown when a device request fails. It is an [ApiException], so screens
/// can handle it the same way as other API errors.
class DeviceApiException extends ApiException {
  const DeviceApiException(super.message, {super.unauthorized});
}
