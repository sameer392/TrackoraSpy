import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mobile_app/models/camera_session.dart';
import 'package:mobile_app/models/family_device.dart';
import 'package:mobile_app/providers/auth_providers.dart';
import 'package:mobile_app/providers/device_providers.dart';
import 'package:mobile_app/providers/session_providers.dart';
import 'package:mobile_app/screens/devices_screen.dart';
import 'package:mobile_app/services/session_api.dart';

import 'support/fakes.dart';

/// Keeps sessions in memory and records what the screen asked for.
class RecordingSessionApi extends SessionApi {
  RecordingSessionApi({List<CameraSession> sessions = const []})
      : sessions = List.of(sessions),
        super(Dio());

  final List<CameraSession> sessions;
  final List<String> requestedCodes = [];
  final List<String> actions = [];

  @override
  Future<List<CameraSession>> listSessions({required String token}) async {
    return List.of(sessions);
  }

  @override
  Future<void> requestSession({required String token, required String deviceCode}) async {
    requestedCodes.add(deviceCode);
  }

  @override
  Future<void> acceptSession({required String token, required int id}) async {
    actions.add('accept:$id');
  }

  @override
  Future<void> denySession({required String token, required int id}) async {
    actions.add('deny:$id');
  }

  @override
  Future<void> endSession({required String token, required int id}) async {
    actions.add('end:$id');
  }

  @override
  Future<void> cancelSession({required String token, required int id}) async {
    actions.add('cancel:$id');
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

Widget _screen({
  required FakeDeviceApi deviceApi,
  RecordingSessionApi? sessionApi,
}) {
  return ProviderScope(
    overrides: [
      deviceApiProvider.overrideWithValue(deviceApi),
      sessionApiProvider.overrideWithValue(sessionApi ?? RecordingSessionApi()),
      tokenStorageProvider.overrideWithValue(FakeTokenStorage()..saved = 'tok-123'),
    ],
    child: const MaterialApp(home: DevicesScreen()),
  );
}

/// Ends the test's widget tree so the screen's refresh timer is cancelled.
Future<void> _close(WidgetTester tester) => tester.pumpWidget(const SizedBox());

void main() {
  testWidgets('tapping a device opens its details', (tester) async {
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await tester.pumpWidget(_screen(deviceApi: FakeDeviceApi(devices: [_phone, _tablet])));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('device-2')));
    await tester.pumpAndSettle();

    expect(find.text('Kids Tablet'), findsWidgets);
    expect(find.text('DEV-002'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.byKey(const Key('delete-device')), findsOneWidget);
    await _close(tester);
  });

  testWidgets('Request live view sends a request for this device without typing an ID',
      (tester) async {
        addTearDown(() => tester.pumpWidget(const SizedBox()));
    final sessionApi = RecordingSessionApi();
    await tester.pumpWidget(_screen(
      deviceApi: FakeDeviceApi(devices: [_phone]),
      sessionApi: sessionApi,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('device-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('request-live-view')));
    await tester.pumpAndSettle();

    expect(sessionApi.requestedCodes, ['DEV-001']);
    expect(find.text('Live view requested. Waiting for the owner.'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a pending request for this device shows Approve and Deny, and no request button',
      (tester) async {
        addTearDown(() => tester.pumpWidget(const SizedBox()));
    final sessionApi = RecordingSessionApi(sessions: [
      const CameraSession(id: 7, deviceId: 1, requestedByUserId: 9, status: 'requested'),
    ]);
    await tester.pumpWidget(_screen(
      deviceApi: FakeDeviceApi(devices: [_phone]),
      sessionApi: sessionApi,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('device-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('request-live-view')), findsNothing);
    expect(find.byKey(const Key('approve-live')), findsOneWidget);
    expect(find.byKey(const Key('deny-live')), findsOneWidget);

    await tester.tap(find.byKey(const Key('approve-live')));
    await tester.pumpAndSettle();
    expect(sessionApi.actions, ['accept:7']);
    await _close(tester);
  });

  testWidgets('cancelling the confirmation keeps the device', (tester) async {
    addTearDown(() => tester.pumpWidget(const SizedBox()));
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
    await _close(tester);
  });

  testWidgets('confirming delete removes the device and returns to the list',
      (tester) async {
        addTearDown(() => tester.pumpWidget(const SizedBox()));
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
    await _close(tester);
  });

  testWidgets('a refused delete shows the message and keeps the device', (tester) async {
    addTearDown(() => tester.pumpWidget(const SizedBox()));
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
    await _close(tester);
  });
}
