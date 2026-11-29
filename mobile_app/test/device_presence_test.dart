import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_app/models/family_device.dart';

void main() {
  FamilyDevice device({String status = 'active', bool online = false}) => FamilyDevice(
        id: 1,
        deviceName: 'Phone',
        deviceId: 'DEV-1',
        status: status,
        online: online,
      );

  test('a device the server reports as online shows Online', () {
    expect(device(online: true).presenceLabel, 'Online');
  });

  test('a device the server reports as not online shows Offline', () {
    expect(device().presenceLabel, 'Offline');
  });

  test('a stopped device shows Inactive even if the server reported it online', () {
    expect(device(status: 'inactive', online: true).presenceLabel, 'Inactive');
  });

  test('the online flag is read from the API response', () {
    final d = FamilyDevice.fromJson({
      'id': 4,
      'device_name': 'Kids Tablet',
      'device_id': 'DEV-4',
      'status': 'active',
      'last_seen_at': null,
      'online': true,
    });
    expect(d.online, isTrue);
    expect(d.presenceLabel, 'Online');
  });
}
