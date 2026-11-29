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

/// Thrown when the device list cannot be loaded.
class DeviceApiException implements Exception {
  const DeviceApiException(this.message, {this.unauthorized = false});

  final String message;

  /// True when the server rejected the token (HTTP 401).
  final bool unauthorized;

  @override
  String toString() => message;
}
