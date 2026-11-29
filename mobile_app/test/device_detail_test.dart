import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mobile_app/models/family_device.dart';
import 'package:mobile_app/providers/auth_providers.dart';
import 'package:mobile_app/providers/device_providers.dart';
import 'package:dio/dio.dart';
import 'package:mobile_app/providers/session_providers.dart';
import 'package:mobile_app/screens/devices_screen.dart';
import 'package:mobile_app/services/session_api.dart';

import 'support/fakes.dart';

/// Records the device codes that were requested.
class RecordingSessionApi extends SessionApi {
  RecordingSessionApi() : super(Dio());

  final List<String> requestedCodes = [];

  @override
  Future<void> requestSession({required String token, required String deviceCode}) async {
    requestedCodes.add(deviceCode);
  }
}

final _phone = FamilyDevice(
  id: 1,
  deviceName: 'Asha Phone',
  deviceId: 'DEV-001',
  status: 'active',
  lastSeenAt: DateTime.utc(2026, 11, 29, 8, 30),
);

final _tablet = FamilyDevice(
  id: 2,
  deviceName: 'Kids Tablet',
  deviceId: 'DEV-002',
  status: 'pending',
);

Widget _screen({required FakeDeviceApi deviceApi}) {
  return ProviderScope(
    overrides: [
      deviceApiProvider.overrideWithValue(deviceApi),
      tokenStorageProvider.overrideWithValue(FakeTokenStorage()..saved = 'tok-123'),
    ],
    child: const MaterialApp(home: DevicesScreen()),
  );
}

void main() {
  testWidgets('tapping a device opens its details', (tester) async {
    await tester.pumpWidget(_screen(deviceApi: FakeDeviceApi(devices: [_phone, _tablet])));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('device-2')));
    await tester.pumpAndSettle();

    expect(find.text('Kids Tablet'), findsWidgets);
    expect(find.text('DEV-002'), findsOneWidget);
    expect(find.text('pending'), findsOneWidget);
    expect(find.byKey(const Key('delete-device')), findsOneWidget);
  });

  testWidgets('Request live view sends a request for this device without typing an ID',
      (tester) async {
    final sessionApi = RecordingSessionApi();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        deviceApiProvider.overrideWithValue(FakeDeviceApi(devices: [_phone])),
        sessionApiProvider.overrideWithValue(sessionApi),
        tokenStorageProvider.overrideWithValue(FakeTokenStorage()..saved = 'tok-123'),
      ],
      child: const MaterialApp(home: DevicesScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('device-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('request-live-view')));
    await tester.pumpAndSettle();

    expect(sessionApi.requestedCodes, ['DEV-001']);
    expect(find.text('Live view requested. Waiting for the owner.'), findsOneWidget);
  });

  testWidgets('cancelling the confirmation keeps the device', (tester) async {
    final api = FakeDeviceApi(devices: [_phone]);
    await tester.pumpWidget(_screen(deviceApi: api));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('device-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('delete-device')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cancel-delete')));
    await tester.pumpAndSettle();

    expect(api.devices, hasLength(1));
    expect(find.byKey(const Key('delete-device')), findsOneWidget);
  });

  testWidgets('confirming delete removes the device and returns to the list',
      (tester) async {
    final api = FakeDeviceApi(devices: [_phone, _tablet]);
    await tester.pumpWidget(_screen(deviceApi: api));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('device-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('delete-device')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();

    expect(api.devices.map((d) => d.id), [2]);
    expect(find.byKey(const Key('device-1')), findsNothing);
    expect(find.byKey(const Key('device-2')), findsOneWidget);
    expect(find.byKey(const Key('delete-device')), findsNothing);
  });

  testWidgets('a refused delete shows the message and keeps the device', (tester) async {
    final api = FakeDeviceApi(devices: [_phone])
      ..revokeError = const DeviceApiException('That device could not be deleted.');
    await tester.pumpWidget(_screen(deviceApi: api));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('device-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('delete-device')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();

    expect(find.text('That device could not be deleted.'), findsOneWidget);
    expect(api.devices, hasLength(1));
  });
}
